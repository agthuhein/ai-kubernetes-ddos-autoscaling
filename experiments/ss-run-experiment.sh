#!/usr/bin/env bash
# SeatSurge experiments - one command per experiment.
# Resets the app, configures the detector proxy + HPA, warms up, runs the
# traffic, records everything, waits for scale-down, and saves the results to
# experiments/results/ss-<exp>-<timestamp>/.
#
# Usage:  experiments/ss-run-experiment.sh exp1      (make exp1)
#
# Env:    EVENT_TARGET=50  HPA target, req/s per event-service pod
#                          (from calibration: PROFILE=users make calibrate)
#         COOLDOWN=480     max seconds to wait for scale-down after the load
#
# Scaling target: event-service (the service behind the public browse pages).
# user-service and booking-service stay at 1 pod.
# Lab use only: all traffic stays inside the local kind cluster and targets
# only our own SeatSurge app.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
EXP="${1:-}"
T="${EVENT_TARGET:-50}"
COOLDOWN="${COOLDOWN:-480}"
NS=seatsurge
DEP=event-service
GW=gateway

log() { printf '\n\033[1;34m[%s] %s\033[0m\n' "$(date +%H:%M:%S)" "$*"; }
die() { printf '\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }

# --------------------------------------------------------------------------
# Experiment definitions (one place to change the plan)
#   HPA          naive = all requests, legit = legit-only
#   BLOCK        proxy drops requests it labels "attack"
#   LEGIT_ARGS   k6 ss-users.js settings (rates are multiples of the target T)
# --------------------------------------------------------------------------
NOISE_FP=0; NOISE_FN=0
case "$EXP" in
  exp1)
    # A normal busy day: from T/2 (1 pod is enough) up to 3*T, hold, back down.
    # About 85% of it goes to event-service -> expected: the HPA scales to
    # about 3 pods and back to 1. (3*T, not 4*T: at ~1200 req/s the shared
    # MySQL, not event-service, becomes the limit on this laptop.)
    TITLE="Exp 1 - Baseline (legit traffic only)"
    HPA=naive; BLOCK=false
    LEGIT_ARGS="BASE=$(( T / 2 )) RATE=$(( T * 3 )) RAMP_UP=120 HOLD=180 RAMP_DOWN=60" ;;
  exp2|exp3a|exp3b|exp4a|exp4b|exp5a|exp5b|exp6)
    die "$EXP has its own runner: run make $EXP" ;;
  *)
    die "usage: $0 exp1" ;;
esac

OUT="experiments/results/ss-${EXP}${RESULT_SUFFIX:-}-$(date +%Y%m%d-%H%M%S)"   # RESULT_SUFFIX=-gke in the cloud
mkdir -p "$OUT"
EVENTS="$OUT/events.csv"; echo "epoch,event" > "$EVENTS"
event() { echo "$(date +%s),$1" >> "$EVENTS"; log "$1"; }

cat > "$OUT/config.txt" <<CFG
experiment: SeatSurge $TITLE
target: event-service pods
hpa: $HPA   target: $T req/s per pod   block_attack: $BLOCK   noise_fp: $NOISE_FP   noise_fn: $NOISE_FN
legit:  $LEGIT_ARGS
attack: none
started: $(date)
CFG
log "$TITLE  ->  results in $OUT"

# --------------------------------------------------------------------------
# 1. Preflight + reset
# --------------------------------------------------------------------------
kubectl get nodes >/dev/null 2>&1 || die "cluster not reachable. Run: make up"
kubectl -n $NS get deploy $DEP $GW >/dev/null 2>&1 || die "SeatSurge not deployed. Run: make up"
# The adapter re-reads Prometheus about once a minute, so right after
# "make up" the SeatSurge metrics can take 1-2 minutes to appear.
for i in $(seq 1 36); do
  kubectl get --raw "/apis/external.metrics.k8s.io/v1beta1" 2>/dev/null \
    | grep -q seatsurge_total_requests_per_second && break
  [ "$i" = 1 ] && log "Waiting for the adapter to publish the SeatSurge metrics (up to 3 min)"
  [ "$i" = 36 ] && die "adapter has no SeatSurge metrics after 3 min. Run: make adapter-reload"
  sleep 5
done

log "Reset: stop load, remove HPA, configure proxy, event-service -> 1 pod"
kubectl -n loadgen delete jobs -l app=k6 --ignore-not-found >/dev/null 2>&1 || true
kubectl -n $NS delete hpa $DEP --ignore-not-found >/dev/null
# 'set env' only restarts the gateway if a value really changes
kubectl -n $NS set env deploy/$GW -c proxy \
  BLOCK_ATTACK="$BLOCK" NOISE_FP="$NOISE_FP" NOISE_FN="$NOISE_FN" >/dev/null
kubectl -n $NS rollout status deploy/$GW --timeout=5m >/dev/null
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
# 4. Traffic
# --------------------------------------------------------------------------
T0=$(date +%s)
event "legit traffic start ($LEGIT_ARGS)"
# shellcheck disable=SC2086
K6_DETACH="$OUT/.legit" ./loadgen/run-k6.sh ss-users.js legit-load $LEGIT_ARGS >/dev/null
JOB=$(cat "$OUT/.legit")

log "Running... watch live in another terminal with:  make watch"
while :; do
  s=$(kubectl -n loadgen get job "$JOB" -o jsonpath='{.status.succeeded}{"/"}{.status.failed}' 2>/dev/null || echo "/")
  case "$s" in 1/*|*/1) break ;; esac
  printf '\r  %s  event-service pods=%s  metric=%s   ' "$(date +%H:%M:%S)" \
    "$(kubectl -n $NS get deploy $DEP -o jsonpath='{.status.replicas}')" "$(hpa_value)"
  sleep 10
done
echo
event "legit traffic finished"
kubectl -n loadgen logs "job/$JOB" > "$OUT/k6-legit.log" 2>&1 || true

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

# --------------------------------------------------------------------------
# 6. Export Prometheus series for the run window (via the API server proxy)
# --------------------------------------------------------------------------
log "Exporting Prometheus data"
PROM="/api/v1/namespaces/monitoring/services/kps-prometheus:9090/proxy/api/v1/query_range"
prom() { # name query
  local q; q=$(python3 -c 'import sys,urllib.parse;print(urllib.parse.quote(sys.argv[1]))' "$2" 2>/dev/null) || return 0
  kubectl get --raw "${PROM}?query=${q}&start=${T0}&end=${T1}&step=5" > "$OUT/prom-$1.json" 2>/dev/null || true
}
prom traffic_by_verdict  "sum(rate(proxy_requests_total{namespace=\"$NS\",backend=\"event\"}[30s])) by (verdict)"
prom traffic_by_backend  "sum(rate(proxy_requests_total{namespace=\"$NS\"}[30s])) by (backend, verdict)"
prom replicas            "kube_deployment_status_replicas{namespace=\"$NS\",deployment=\"$DEP\"}"
prom cpu_by_pod          "sum(rate(container_cpu_usage_seconds_total{namespace=\"$NS\",container!=\"\",container!=\"POD\"}[1m])) by (pod)"
for p in 50 90 95 99; do
  prom "legit_p${p}_ms" "max(k6_http_req_duration_p${p}{traffic=\"legit\"}) * 1000"
done

# --------------------------------------------------------------------------
# 7. Summary
# --------------------------------------------------------------------------
pick() { grep -m1 "$2" "$1" 2>/dev/null | sed 's/^ *//' || true; }
STATS=$(awk -F, -v t0="$T0" 'NR>1 && $2!="" {
    s+=$2; if ($2>max) {max=$2; tmax=$1-t0}; extra+=($2-1) }
  END { printf "max_replicas=%d\n", max
        if (max <= 1) print "time_to_max_s=n/a   (never scaled)"
        else printf "time_to_max_s=%d   (from traffic start)\n", tmax
        printf "pod_minutes=%.1f\nextra_pod_minutes=%.1f   (pods above 1)\n", s*5/60, extra*5/60 }' "$REC")

{
  echo "# SeatSurge $TITLE"
  echo; echo '```'; cat "$OUT/config.txt"; echo '```'
  echo; echo "## Scaling (event-service)"; echo '```'; echo "$STATS"; echo '```'
  echo; echo "## Events"; echo '```'; awk -F, -v t0="$T0" 'NR>1{printf "+%4ds  %s\n", $1-t0, $2}' "$EVENTS"; echo '```'
  echo; echo "## Legit users (k6, all endpoints)"; echo '```'
  pick "$OUT/k6-legit.log" "http_req_duration\.\.\."; pick "$OUT/k6-legit.log" "http_req_failed\.\.\."
  pick "$OUT/k6-legit.log" "http_reqs\.\.\."; pick "$OUT/k6-legit.log" "dropped_iterations"
  pick "$OUT/k6-legit.log" "checks_succeeded"; echo '```'
} > "$OUT/summary.md"
rm -f "$OUT"/.warmup "$OUT"/.legit

python3 analysis/plot_run.py "$OUT" 2>/dev/null || echo "(chart skipped: python3/matplotlib not available)"

kubectl -n loadgen delete jobs -l app=k6 --ignore-not-found >/dev/null 2>&1 || true
kubectl -n $NS delete hpa $DEP --ignore-not-found >/dev/null
log "DONE. Results:"
cat "$OUT/summary.md"
echo; echo "Folder: $OUT"
