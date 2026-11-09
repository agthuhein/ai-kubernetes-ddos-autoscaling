#!/usr/bin/env bash
# SeatSurge ATTACK experiments (Exp 2, 3, 4) - one command per experiment.
# (Exp 1 has its own runner: experiments/ss-run-experiment.sh - unchanged.)
#
# Resets the app, configures the detector proxy + HPA, warms up, runs steady
# legit traffic plus an HTTP flood, records everything, waits for scale-down,
# and saves the results to experiments/results/ss-<exp>-<timestamp>/.
#
# Usage:  experiments/ss-run-attack-experiment.sh exp2            (make exp2)
#         experiments/ss-run-attack-experiment.sh exp3            (make exp3)
#         NOISE=0.10 experiments/ss-run-attack-experiment.sh exp4 (make exp4 NOISE=0.10)
#
# Env:    EVENT_TARGET=200  HPA target, req/s per event-service pod (as in Exp 1)
#         ATTACK_X=4        attack peak = ATTACK_X * EVENT_TARGET req/s
#         NOISE=0.10        Exp 4: detector error rate (false positives AND negatives)
#         COOLDOWN=480      max seconds to wait for scale-down after the load
#
# Timeline (same in Exp 2, 3, 4 so they can be compared):
#   0 s     legit users start: steady T/2 req/s for 12 min (1 pod is enough)
#   60 s    attack starts: 0 -> ATTACK_X*T req/s over 3 min, holds 2 min
#   360 s   attack stops; legit continues -> recovery is visible
#   720 s   legit stops; cool-down until the HPA is back at 1 pod
#
# LAB USE ONLY: the attack runs on the attack-load node of the local kind
# cluster and only targets our own SeatSurge gateway (the k6 script refuses
# any other address).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
EXP="${1:-}"
T="${EVENT_TARGET:-200}"
ATTACK_X="${ATTACK_X:-4}"
NOISE="${NOISE:-0.10}"
COOLDOWN="${COOLDOWN:-480}"
NS=seatsurge
DEP=event-service
GW=gateway

log() { printf '\n\033[1;34m[%s] %s\033[0m\n' "$(date +%H:%M:%S)" "$*"; }
die() { printf '\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }

# --------------------------------------------------------------------------
# Experiment definitions
#   HPA     naive = scale on ALL requests to event-service, legit = legit only
#   BLOCK   detector proxy drops requests it labels "attack"
#   NOISE   detector mistakes (Exp 4): legit wrongly blocked / attack let through
# --------------------------------------------------------------------------
NOISE_FP=0; NOISE_FN=0
case "$EXP" in
  exp2)
    TITLE="Exp 2 - Naive HPA under attack (no defence)"
    HPA=naive; BLOCK=false ;;
  exp3)
    TITLE="Exp 3 - Perfect detector (block attack, scale on legit)"
    HPA=legit; BLOCK=true ;;
  exp4)
    TITLE="Exp 4 - Imperfect detector (error rate $NOISE)"
    HPA=legit; BLOCK=true; NOISE_FP="$NOISE"; NOISE_FN="$NOISE" ;;
  *)
    die "usage: $0 exp2|exp3|exp4   (Exp 1: experiments/ss-run-experiment.sh)" ;;
esac
LEGIT_ARGS="RATE=$(( T / 2 )) HOLD=720"
ATTACK_ARGS="RATE=$(( T * ATTACK_X )) RAMP=180 DURATION=300"
ATTACK_DELAY=60

RUN="$EXP"; [ "$EXP" = exp4 ] && RUN="exp4-noise$(awk "BEGIN{printf \"%d\", $NOISE*100}")"
OUT="experiments/results/ss-${RUN}-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$OUT"
EVENTS="$OUT/events.csv"; echo "epoch,event" > "$EVENTS"
event() { echo "$(date +%s),$1" >> "$EVENTS"; log "$1"; }

cat > "$OUT/config.txt" <<CFG
experiment: SeatSurge $TITLE
target: event-service pods
hpa: $HPA   target: $T req/s per pod   block_attack: $BLOCK   noise_fp: $NOISE_FP   noise_fn: $NOISE_FN
legit:  ss-users.js $LEGIT_ARGS
attack: ss-attack-flood.js $ATTACK_ARGS (starts ${ATTACK_DELAY}s after legit)
started: $(date)
CFG
log "$TITLE  ->  results in $OUT"

# --------------------------------------------------------------------------
# 1. Preflight + reset
# --------------------------------------------------------------------------
kubectl get nodes >/dev/null 2>&1 || die "cluster not reachable. Run: make up"
kubectl -n $NS get deploy $DEP $GW >/dev/null 2>&1 || die "SeatSurge not deployed. Run: make up"
for i in $(seq 1 36); do
  kubectl get --raw "/apis/external.metrics.k8s.io/v1beta1" 2>/dev/null \
    | grep -q seatsurge_legit_requests_per_second && break
  [ "$i" = 1 ] && log "Waiting for the adapter to publish the SeatSurge metrics (up to 3 min)"
  [ "$i" = 36 ] && die "adapter has no SeatSurge metrics after 3 min. Run: make adapter-reload"
  sleep 5
done

log "Reset: stop load, remove HPA, configure proxy (block=$BLOCK noise=$NOISE_FP), event-service -> 1 pod"
kubectl -n loadgen delete jobs -l app=k6 --ignore-not-found >/dev/null 2>&1 || true
kubectl -n $NS delete hpa $DEP --ignore-not-found >/dev/null
# 'set env' restarts the gateway only if a value really changes
kubectl -n $NS set env deploy/$GW -c proxy \
  BLOCK_ATTACK="$BLOCK" NOISE_FP="$NOISE_FP" NOISE_FN="$NOISE_FN" >/dev/null
kubectl -n $NS rollout status deploy/$GW --timeout=5m >/dev/null
sleep 10   # Nginx needs a few seconds to look up the pod addresses after a restart
kubectl -n $NS scale deploy/$DEP --replicas=1 >/dev/null
kubectl -n $NS rollout status deploy/$DEP --timeout=5m >/dev/null
for _ in $(seq 1 60); do
  r=$(kubectl -n $NS get deploy $DEP -o jsonpath='{.status.replicas}')
  ready=$(kubectl -n $NS get deploy $DEP -o jsonpath='{.status.readyReplicas}')
  [ "$r" = "1" ] && [ "$ready" = "1" ] && break
  sleep 5
done

# --------------------------------------------------------------------------
# 2. Warm-up + HPA (the metric must be a number before the run starts)
# --------------------------------------------------------------------------
HPA_FILE="k8s/autoscaling/seatsurge/hpa-event-$HPA.yaml"
log "Warm-up (60 s light traffic) and attach HPA ($HPA, target $T req/s per pod)"
K6_DETACH="$OUT/.warmup" ./loadgen/run-k6.sh ss-users.js legit-load "RATE=$(( T / 2 ))" HOLD=60 >/dev/null
sed "s/__TARGET__/$T/" "$HPA_FILE" | kubectl apply -f - >/dev/null
hpa_value() {
  kubectl -n $NS get hpa $DEP -o jsonpath='{.status.currentMetrics[0].external.current.averageValue}' 2>/dev/null || true
}
v=""
for _ in $(seq 1 36); do
  v=$(hpa_value)
  [ -n "$v" ] && break
  sleep 5
done
[ -n "$v" ] || die "HPA metric still <unknown> after 3 min. Check: make metric-check"
echo "HPA sees metric: $v (per pod)"
wj=$(cat "$OUT/.warmup")
kubectl -n loadgen wait --for=condition=complete "job/$wj" --timeout=180s >/dev/null 2>&1 || true
sleep 20

# --------------------------------------------------------------------------
# 3. Recorder (every 5 s): replicas, ready, HPA metric (req/s per pod)
# --------------------------------------------------------------------------
REC="$OUT/replicas.csv"
echo "epoch,replicas,ready,hpa_metric" > "$REC"
(
  while true; do
    line=$(kubectl -n $NS get deploy $DEP -o jsonpath='{.status.replicas},{.status.readyReplicas}' 2>/dev/null || echo ",")
    echo "$(date +%s),$line,$(hpa_value)" >> "$REC"
    sleep 5
  done
) &
REC_PID=$!
trap 'kill $REC_PID 2>/dev/null || true' EXIT

# --------------------------------------------------------------------------
# 4. Traffic: legit users, then the attack ATTACK_DELAY seconds later
# --------------------------------------------------------------------------
T0=$(date +%s)
event "legit traffic start ($LEGIT_ARGS)"
# shellcheck disable=SC2086
K6_DETACH="$OUT/.legit" ./loadgen/run-k6.sh ss-users.js legit-load $LEGIT_ARGS >/dev/null
sleep "$ATTACK_DELAY"
event "attack start ($ATTACK_ARGS)"
# shellcheck disable=SC2086
K6_DETACH="$OUT/.attack" ./loadgen/run-k6.sh ss-attack-flood.js attack-load $ATTACK_ARGS >/dev/null
LEGIT_JOB=$(cat "$OUT/.legit"); ATTACK_JOB=$(cat "$OUT/.attack")

job_done() {   # job finished (succeeded or failed)?
  local s
  s=$(kubectl -n loadgen get job "$1" -o jsonpath='{.status.succeeded}{"/"}{.status.failed}' 2>/dev/null || echo "/")
  case "$s" in 1/*|*/1) return 0 ;; *) return 1 ;; esac
}

log "Running... watch live in another terminal with:  make watch"
ATTACK_RUNNING=1
while :; do
  if [ "$ATTACK_RUNNING" = 1 ] && job_done "$ATTACK_JOB"; then
    echo; event "attack finished"
    kubectl -n loadgen logs "job/$ATTACK_JOB" > "$OUT/k6-attack.log" 2>&1 || true
    ATTACK_RUNNING=0
  fi
  if job_done "$LEGIT_JOB"; then
    echo; event "legit traffic finished"
    kubectl -n loadgen logs "job/$LEGIT_JOB" > "$OUT/k6-legit.log" 2>&1 || true
    break
  fi
  printf '\r  %s  event-service pods=%s  metric=%s  attack=%s   ' "$(date +%H:%M:%S)" \
    "$(kubectl -n $NS get deploy $DEP -o jsonpath='{.status.replicas}')" "$(hpa_value)" \
    "$([ "$ATTACK_RUNNING" = 1 ] && echo on || echo off)"
  sleep 10
done
if [ "$ATTACK_RUNNING" = 1 ]; then   # should not happen (attack is shorter), but be safe
  kubectl -n loadgen wait --for=condition=complete "job/$ATTACK_JOB" --timeout=300s >/dev/null 2>&1 || true
  event "attack finished"
  kubectl -n loadgen logs "job/$ATTACK_JOB" > "$OUT/k6-attack.log" 2>&1 || true
fi

# --------------------------------------------------------------------------
# 5. Cool-down: keep recording until back to 1 pod (or COOLDOWN seconds)
# --------------------------------------------------------------------------
log "Cool-down: waiting for scale-down to 1 pod (max ${COOLDOWN}s)"
end=$(( $(date +%s) + COOLDOWN ))
while [ "$(date +%s)" -lt "$end" ]; do
  r=$(kubectl -n $NS get deploy $DEP -o jsonpath='{.status.replicas}')
  printf '\r  %s  event-service pods=%s   ' "$(date +%H:%M:%S)" "$r"
  [ "$r" = "1" ] && break
  sleep 10
done
echo
sleep 10
event "run end"
kill $REC_PID 2>/dev/null || true
wait $REC_PID 2>/dev/null || true
T1=$(date +%s)
TA=$(awk -F, '/attack start/{print $1; exit}' "$EVENTS")
TB=$(awk -F, '/attack finished/{print $1; exit}' "$EVENTS"); TB=${TB:-$T1}

# --------------------------------------------------------------------------
# 6. Export Prometheus series for the run window (via the API server proxy)
# --------------------------------------------------------------------------
log "Exporting Prometheus data"
PROM_API="/api/v1/namespaces/monitoring/services/kps-prometheus:9090/proxy/api/v1"
urlq() { python3 -c 'import sys,urllib.parse;print(urllib.parse.quote(sys.argv[1]))' "$1"; }
prom() { # name query  -> time series over the whole run
  kubectl get --raw "${PROM_API}/query_range?query=$(urlq "$2")&start=${T0}&end=${T1}&step=5" \
    > "$OUT/prom-$1.json" 2>/dev/null || true
}
prom_now() { # query at time t -> single number (or empty)
  kubectl get --raw "${PROM_API}/query?query=$(urlq "$1")&time=$2" 2>/dev/null \
    | python3 -c 'import sys,json; r=json.load(sys.stdin)["data"]["result"]; print(round(float(r[0]["value"][1]),1) if r else "")' 2>/dev/null || true
}
prom traffic_by_verdict  "sum(rate(proxy_requests_total{namespace=\"$NS\",backend=\"event\"}[30s])) by (verdict)"
prom traffic_by_backend  "sum(rate(proxy_requests_total{namespace=\"$NS\"}[30s])) by (backend, verdict)"
prom replicas            "kube_deployment_status_replicas{namespace=\"$NS\",deployment=\"$DEP\"}"
prom cpu_by_pod          "sum(rate(container_cpu_usage_seconds_total{namespace=\"$NS\",container!=\"\",container!=\"POD\"}[1m])) by (pod)"
for p in 50 90 95 99; do
  prom "legit_p${p}_ms"  "max(k6_http_req_duration_p${p}{traffic=\"legit\"}) * 1000"
  prom "attack_p${p}_ms" "max(k6_http_req_duration_p${p}{traffic=\"attack\"}) * 1000"
done

# Legit users DURING the attack window only (the part that matters most)
WIN=$(( TB - TA )); [ "$WIN" -gt 0 ] || WIN=1
LEGIT_P95_ATT=$(prom_now "max_over_time(max(k6_http_req_duration_p95{traffic=\"legit\"})[${WIN}s:15s]) * 1000" "$TB")
LEGIT_P99_ATT=$(prom_now "max_over_time(max(k6_http_req_duration_p99{traffic=\"legit\"})[${WIN}s:15s]) * 1000" "$TB")
LEGIT_REQ_ATT=$(prom_now "sum(increase(k6_http_reqs_total{traffic=\"legit\"}[${WIN}s]))" "$TB")
# "or vector(0)": no matching requests (e.g. no failures) means 0, not "unknown"
LEGIT_FAIL_ATT=$(prom_now "sum(increase(k6_http_reqs_total{traffic=\"legit\",expected_response=\"false\"}[${WIN}s])) or vector(0)" "$TB")
ATT_SEEN=$(prom_now "sum(increase(proxy_requests_total{namespace=\"$NS\",verdict=\"attack\"}[${WIN}s])) or vector(0)" "$TB")
# Detector mistakes as the users see them (whole run; matters for Exp 4):
#   legit blocked  = legit requests answered 403 by the proxy (false positives)
#   attack passed  = attack requests NOT answered 403 (false negatives, or no blocking at all)
LEGIT_BLOCKED=$(prom_now "sum(increase(k6_http_reqs_total{traffic=\"legit\",status=\"403\"}[$(( T1 - T0 ))s])) or vector(0)" "$T1")
ATTACK_PASSED=$(prom_now "sum(increase(k6_http_reqs_total{traffic=\"attack\",status!=\"403\"}[$(( T1 - T0 ))s])) or vector(0)" "$T1")

# --------------------------------------------------------------------------
# 7. Summary
# --------------------------------------------------------------------------
pick() { grep -m1 "$2" "$1" 2>/dev/null | sed 's/^ *//' || true; }
STATS=$(awk -F, -v t0="$T0" -v ta="$TA" 'NR>1 && $2!="" {
    s+=$2; if ($2>max) {max=$2; tmax=$1-t0; tmaxa=$1-ta}; extra+=($2-1) }
  END { printf "max_replicas=%d\n", max
        if (max <= 1) { print "time_to_max_s=n/a   (never scaled)" }
        else printf "time_to_max_s=%d   (from legit start)\ntime_to_max_after_attack_s=%d\n", tmax, tmaxa
        printf "pod_minutes=%.1f\nextra_pod_minutes=%.1f   (pods above 1)\n", s*5/60, extra*5/60 }' "$REC")

{
  echo "# SeatSurge $TITLE"
  echo; echo '```'; cat "$OUT/config.txt"; echo '```'
  echo; echo "## Scaling (event-service)"; echo '```'; echo "$STATS"; echo '```'
  echo; echo "## Events"; echo '```'; awk -F, -v t0="$T0" 'NR>1{printf "+%4ds  %s\n", $1-t0, $2}' "$EVENTS"; echo '```'
  echo; echo "## Legit users DURING the attack (${WIN} s window)"; echo '```'
  echo "requests=${LEGIT_REQ_ATT:-?}   failed=${LEGIT_FAIL_ATT:-?}"
  echo "worst P95=${LEGIT_P95_ATT:-?} ms   worst P99=${LEGIT_P99_ATT:-?} ms   (worst moment during the attack, k6 via Prometheus)"
  echo "requests labelled \"attack\" by the detector: ${ATT_SEEN:-?}"
  echo '```'
  echo; echo "## Detector mistakes (whole run)"; echo '```'
  echo "legit requests wrongly blocked (403, false positives): ${LEGIT_BLOCKED:-?}"
  echo "attack requests let through to the app (not 403):     ${ATTACK_PASSED:-?}"
  echo '```'
  echo; echo "## Legit users (k6, whole 12 min run)"; echo '```'
  pick "$OUT/k6-legit.log" "http_req_duration\.\.\."; pick "$OUT/k6-legit.log" "http_req_failed\.\.\."
  pick "$OUT/k6-legit.log" "http_reqs\.\.\."; pick "$OUT/k6-legit.log" "dropped_iterations"
  pick "$OUT/k6-legit.log" "checks_succeeded"; echo '```'
  echo; echo "## Attack (k6)"; echo '```'
  pick "$OUT/k6-attack.log" "http_req_duration\.\.\."; pick "$OUT/k6-attack.log" "http_req_failed\.\.\."
  pick "$OUT/k6-attack.log" "http_reqs\.\.\."; pick "$OUT/k6-attack.log" "dropped_iterations"; echo '```'
} > "$OUT/summary.md"
rm -f "$OUT"/.warmup "$OUT"/.legit "$OUT"/.attack

python3 analysis/plot_run.py "$OUT" 2>/dev/null || echo "(chart skipped: python3/matplotlib not available)"

kubectl -n loadgen delete jobs -l app=k6 --ignore-not-found >/dev/null 2>&1 || true
kubectl -n $NS delete hpa $DEP --ignore-not-found >/dev/null
# leave the proxy in "count only" mode for the next experiment
kubectl -n $NS set env deploy/$GW -c proxy BLOCK_ATTACK=false NOISE_FP=0 NOISE_FN=0 >/dev/null
log "DONE. Results:"
cat "$OUT/summary.md"
echo; echo "Folder: $OUT    (next: make diagnose)"
