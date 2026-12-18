#!/usr/bin/env bash
# SeatSurge Exp 3 - per-IP RATE LIMITING (the classic defence).
# (Exp 1: ss-run-experiment.sh, Exp 2: ss-run-attack-experiment.sh,
#  Exp 4-6: ss-run-lucid-experiment.sh.)
#
#   experiments/ss-run-ratelimit-experiment.sh exp3a   (make exp3a)  concentrated flood: 1 attacker IP
#   experiments/ss-run-ratelimit-experiment.sh exp3b   (make exp3b)  distributed flood: many attacker IPs
#
# The defence: the detector proxy limits every client IP to LIMIT req/s (burst
# 2 x LIMIT) and answers HTTP 429 above that. It does NOT know who is an
# attacker. The HPA scales on what passes the limit (= what the app receives).
#
# Same timeline and same total traffic as Exp 2, so results can be compared:
#   legit : LEGIT_PODS pods (IPs), together T/2 = 100 req/s, 12 min
#   attack: starts at 60 s, 0 -> ATTACK_X*T = 800 req/s over 3 min, holds 2 min
#     exp3a: from 1 pod (1 IP)          -> 800 req/s from one IP, far above the limit
#     exp3b: from ATTACK_PODS pods (IPs) -> each IP stays BELOW the limit
#
# Env: EVENT_TARGET=200  ATTACK_X=4  LIMIT=30 (req/s per IP)  LEGIT_PODS=5
#      ATTACK_PODS=32  COOLDOWN=480
# LAB USE ONLY: all traffic stays inside the local kind cluster.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
EXP="${1:-}"
T="${EVENT_TARGET:-200}"
ATTACK_X="${ATTACK_X:-4}"
LIMIT="${LIMIT:-30}"
BURST=$(( LIMIT * 2 ))
LEGIT_PODS="${LEGIT_PODS:-5}"
ATTACK_PODS="${ATTACK_PODS:-32}"
COOLDOWN="${COOLDOWN:-480}"
NS=seatsurge
DEP=event-service
GW=gateway

log() { printf '\n\033[1;34m[%s] %s\033[0m\n' "$(date +%H:%M:%S)" "$*"; }
die() { printf '\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }

LEGIT_TOTAL=$(( T / 2 ))
LEGIT_PER_POD=$(( LEGIT_TOTAL / LEGIT_PODS ))
ATTACK_TOTAL=$(( T * ATTACK_X ))
case "$EXP" in
  exp3a)
    TITLE="Exp 3a - Rate limit $LIMIT req/s per IP, concentrated flood (1 IP)"
    ATTACK_DESC="1 pod x $ATTACK_TOTAL req/s"
    ATTACK_PER_POD=$ATTACK_TOTAL ;;
  exp3b)
    TITLE="Exp 3b - Rate limit $LIMIT req/s per IP, distributed flood ($ATTACK_PODS IPs)"
    ATTACK_PER_POD=$(( ATTACK_TOTAL / ATTACK_PODS ))
    ATTACK_DESC="$ATTACK_PODS pods x $ATTACK_PER_POD req/s"
    [ "$ATTACK_PER_POD" -lt "$LIMIT" ] || die "each attacker IP must stay below the limit ($ATTACK_PER_POD >= $LIMIT): raise ATTACK_PODS" ;;
  *) die "usage: $0 exp3a|exp3b" ;;
esac
[ "$LEGIT_PER_POD" -lt "$LIMIT" ] || die "each legit IP must stay below the limit ($LEGIT_PER_POD >= $LIMIT): raise LEGIT_PODS"
LEGIT_ARGS="RATE=$LEGIT_PER_POD HOLD=720 MAXVU=200"
ATTACK_ARGS="RATE=$ATTACK_PER_POD RAMP=180 DURATION=300"
ATTACK_DELAY=60

OUT="experiments/results/ss-${EXP}${RESULT_SUFFIX:-}-$(date +%Y%m%d-%H%M%S)"   # RESULT_SUFFIX=-gke in the cloud
mkdir -p "$OUT"
EVENTS="$OUT/events.csv"; echo "epoch,event" > "$EVENTS"
event() { echo "$(date +%s),$1" >> "$EVENTS"; log "$1"; }

cat > "$OUT/config.txt" <<CFG
experiment: SeatSurge $TITLE
target: event-service pods
hpa: passed   target: $T req/s per pod   rate_limit: $LIMIT req/s per IP (burst $BURST)   block_attack: false
legit:  ss-users.js $LEGIT_PODS pods x ($LEGIT_ARGS) = $LEGIT_TOTAL req/s
attack: ss-attack-flood.js $ATTACK_DESC = $ATTACK_TOTAL req/s ($ATTACK_ARGS, starts ${ATTACK_DELAY}s after legit)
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
    | grep -q seatsurge_passed_requests_per_second && break
  [ "$i" = 1 ] && log "Waiting for the adapter to publish seatsurge_passed_requests_per_second (up to 3 min)"
  [ "$i" = 36 ] && die "adapter has no 'passed' metric. Run: make adapter-reload"
  sleep 5
done

log "Reset: stop load, remove HPA, proxy = rate limit $LIMIT req/s per IP, event-service -> 1 pod"
kubectl -n loadgen delete jobs -l app=k6 --ignore-not-found >/dev/null 2>&1 || true
kubectl -n $NS delete hpa $DEP --ignore-not-found >/dev/null
kubectl -n $NS set env deploy/$GW -c proxy BLOCK_ATTACK=false NOISE_FP=0 NOISE_FN=0 \
  RATE_LIMIT_RPS="$LIMIT" RATE_LIMIT_BURST="$BURST" >/dev/null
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
# 2. Warm-up (from several IPs, below the limit) + HPA
# --------------------------------------------------------------------------
log "Warm-up (60 s light traffic from $LEGIT_PODS IPs) and attach HPA (passed, target $T req/s per pod)"
K6_DETACH="$OUT/.warmup" ./loadgen/run-k6-multi.sh ss-users.js legit-load "$LEGIT_PODS" \
  "RATE=$LEGIT_PER_POD" HOLD=60 MAXVU=200 >/dev/null
sed "s/__TARGET__/$T/" k8s/autoscaling/seatsurge/hpa-event-passed.yaml | kubectl apply -f - >/dev/null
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
job_done() {   # job finished (complete or failed)?
  local c
  c=$(kubectl -n loadgen get job "$1" -o jsonpath='{range .status.conditions[*]}{.type}={.status} {end}' 2>/dev/null || true)
  case "$c" in *Complete=True*|*Failed=True*) return 0 ;; *) return 1 ;; esac
}
wj=$(cat "$OUT/.warmup")
for _ in $(seq 1 36); do job_done "$wj" && break; sleep 5; done
sleep 20

# --------------------------------------------------------------------------
# 3. Recorder (every 5 s): replicas, ready, HPA metric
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
event "legit traffic start ($LEGIT_PODS IPs x $LEGIT_PER_POD req/s)"
# shellcheck disable=SC2086
K6_DETACH="$OUT/.legit" ./loadgen/run-k6-multi.sh ss-users.js legit-load "$LEGIT_PODS" $LEGIT_ARGS >/dev/null
sleep "$ATTACK_DELAY"
event "attack start ($ATTACK_DESC)"
if [ "$EXP" = exp3a ]; then
  # shellcheck disable=SC2086
  K6_DETACH="$OUT/.attack" ./loadgen/run-k6.sh ss-attack-flood.js attack-load $ATTACK_ARGS >/dev/null
else
  # shellcheck disable=SC2086
  K6_DETACH="$OUT/.attack" ./loadgen/run-k6-multi.sh ss-attack-flood.js attack-load "$ATTACK_PODS" \
    $ATTACK_ARGS MAXVU=50 >/dev/null
fi
LEGIT_JOB=$(cat "$OUT/.legit"); ATTACK_JOB=$(cat "$OUT/.attack")

save_logs() {  # job file  (all pods, each line prefixed with the pod name)
  kubectl -n loadgen logs -l job-name="$1" --tail=-1 --prefix --max-log-requests=64 > "$2" 2>&1 || true
}

log "Running... watch live in another terminal with:  make watch"
ATTACK_RUNNING=1
while :; do
  if [ "$ATTACK_RUNNING" = 1 ] && job_done "$ATTACK_JOB"; then
    echo; event "attack finished"
    save_logs "$ATTACK_JOB" "$OUT/k6-attack.log"
    ATTACK_RUNNING=0
  fi
  if job_done "$LEGIT_JOB"; then
    echo; event "legit traffic finished"
    save_logs "$LEGIT_JOB" "$OUT/k6-legit.log"
    break
  fi
  printf '\r  %s  event-service pods=%s  metric=%s  attack=%s   ' "$(date +%H:%M:%S)" \
    "$(kubectl -n $NS get deploy $DEP -o jsonpath='{.status.replicas}')" "$(hpa_value)" \
    "$([ "$ATTACK_RUNNING" = 1 ] && echo on || echo off)"
  sleep 10
done
if [ "$ATTACK_RUNNING" = 1 ]; then
  for _ in $(seq 1 30); do job_done "$ATTACK_JOB" && break; sleep 10; done
  event "attack finished"
  save_logs "$ATTACK_JOB" "$OUT/k6-attack.log"
fi

# --------------------------------------------------------------------------
# 5. Cool-down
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
# 6. Export Prometheus series
# --------------------------------------------------------------------------
log "Exporting Prometheus data"
PROM_API="/api/v1/namespaces/monitoring/services/kps-prometheus:9090/proxy/api/v1"
urlq() { python3 -c 'import sys,urllib.parse;print(urllib.parse.quote(sys.argv[1]))' "$1"; }
prom() {
  kubectl get --raw "${PROM_API}/query_range?query=$(urlq "$2")&start=${T0}&end=${T1}&step=5" \
    > "$OUT/prom-$1.json" 2>/dev/null || true
}
prom_now() {
  kubectl get --raw "${PROM_API}/query?query=$(urlq "$1")&time=$2" 2>/dev/null \
    | python3 -c 'import sys,json; r=json.load(sys.stdin)["data"]["result"]; print(round(float(r[0]["value"][1]),1) if r else "")' 2>/dev/null || true
}
prom traffic_by_verdict  "sum(rate(proxy_requests_total{namespace=\"$NS\",backend=\"event\"}[30s])) by (verdict)"
prom limited_by_verdict  "sum(rate(proxy_ratelimited_total{namespace=\"$NS\",backend=\"event\"}[30s])) by (verdict)"
prom traffic_by_backend  "sum(rate(proxy_requests_total{namespace=\"$NS\"}[30s])) by (backend, verdict)"
prom replicas            "kube_deployment_status_replicas{namespace=\"$NS\",deployment=\"$DEP\"}"
prom cpu_by_pod          "sum(rate(container_cpu_usage_seconds_total{namespace=\"$NS\",container!=\"\",container!=\"POD\"}[1m])) by (pod)"
for p in 50 90 95 99; do
  prom "legit_p${p}_ms"  "max(k6_http_req_duration_p${p}{traffic=\"legit\"}) * 1000"
  prom "attack_p${p}_ms" "max(k6_http_req_duration_p${p}{traffic=\"attack\"}) * 1000"
done

WIN=$(( TB - TA )); [ "$WIN" -gt 0 ] || WIN=1
RUN=$(( T1 - T0 ))
q() { prom_now "$1 or vector(0)" "$2"; }
LEGIT_REQ_ATT=$(q "sum(increase(k6_http_reqs_total{traffic=\"legit\"}[${WIN}s]))" "$TB")
LEGIT_FAIL_ATT=$(q "sum(increase(k6_http_reqs_total{traffic=\"legit\",expected_response=\"false\"}[${WIN}s]))" "$TB")
LEGIT_P95_ATT=$(prom_now "max_over_time(max(k6_http_req_duration_p95{traffic=\"legit\"})[${WIN}s:15s]) * 1000" "$TB")
LEGIT_P99_ATT=$(prom_now "max_over_time(max(k6_http_req_duration_p99{traffic=\"legit\"})[${WIN}s:15s]) * 1000" "$TB")
LEGIT_REQ=$(q "sum(increase(k6_http_reqs_total{traffic=\"legit\"}[${RUN}s]))" "$T1")
LEGIT_FAIL=$(q "sum(increase(k6_http_reqs_total{traffic=\"legit\",expected_response=\"false\"}[${RUN}s]))" "$T1")
# Rate limiter: counted by the proxy itself (all backends, whole run).
# proxy_requests_total counts every request it saw (also the limited ones).
PX="namespace=\"$NS\""
LEGIT_SEEN=$(q "sum(increase(proxy_requests_total{$PX,verdict=\"legit\"}[${RUN}s]))" "$T1")
LEGIT_429=$(q "sum(increase(proxy_ratelimited_total{$PX,verdict=\"legit\"}[${RUN}s]))" "$T1")
ATT_SEEN=$(q "sum(increase(proxy_requests_total{$PX,verdict=\"attack\"}[${RUN}s]))" "$T1")
ATT_429=$(q "sum(increase(proxy_ratelimited_total{$PX,verdict=\"attack\"}[${RUN}s]))" "$T1")
ATT_PASSED=$(python3 -c "import sys; a,b=sys.argv[1:]; print(round(float(a)-float(b),1))" "${ATT_SEEN:-0}" "${ATT_429:-0}" 2>/dev/null || echo "?")
# cross-check from the attacker's side (k6)
ATT_REQ=$(q "sum(increase(k6_http_reqs_total{traffic=\"attack\"}[${RUN}s]))" "$T1")
ATT_OK=$(q "sum(increase(k6_http_reqs_total{traffic=\"attack\",status=\"200\"}[${RUN}s]))" "$T1")

# --------------------------------------------------------------------------
# 7. Summary
# --------------------------------------------------------------------------
STATS=$(awk -F, -v t0="$T0" -v ta="$TA" 'NR>1 && $2!="" {
    s+=$2; if ($2>max) {max=$2; tmax=$1-t0; tmaxa=$1-ta}; extra+=($2-1) }
  END { printf "max_replicas=%d\n", max
        if (max <= 1) { print "time_to_max_s=n/a   (never scaled)" }
        else printf "time_to_max_s=%d   (from legit start)\ntime_to_max_after_attack_s=%d\n", tmax, tmaxa
        printf "pod_minutes=%.1f\nextra_pod_minutes=%.1f   (pods above 1)\n", s*5/60, extra*5/60 }' "$REC")
# k6 end-of-test lines of every pod (each pod = one client IP)
# Exact totals over all pods, from each pod's "http_req_failed ...: 0.38% 57 out of 14690" line.
# (Prometheus can undercount failures: a new error series, e.g. the first 502 of
#  one endpoint in one pod, starts at its first value and increase() misses it.)
k6_totals() { # logfile
  grep -E "http_req_failed\.\.\." "$1" 2>/dev/null \
    | awk '{for(i=1;i<=NF;i++) if($i=="out"){f+=$(i-1); t+=$(i+2)}}
           END{ if (t>0) printf "%d requests, %d failed (%.2f%%)", t, f, 100*f/t; else printf "?" }'
}
per_pod() { # logfile pattern
  grep -E "$2" "$1" 2>/dev/null | sed -E 's/^\[pod\/([^/]+)\/k6\] */\1  /; s/ +/ /g' | sed 's/^/  /' || true
}

{
  echo "# SeatSurge $TITLE"
  echo; echo '```'; cat "$OUT/config.txt"; echo '```'
  echo; echo "## Scaling (event-service)"; echo '```'; echo "$STATS"; echo '```'
  echo; echo "## Events"; echo '```'; awk -F, -v t0="$T0" 'NR>1{printf "+%4ds  %s\n", $1-t0, $2}' "$EVENTS"; echo '```'
  echo; echo "## Legit users DURING the attack (${WIN} s window)"; echo '```'
  echo "requests=${LEGIT_REQ_ATT:-?}   failed=${LEGIT_FAIL_ATT:-?}"
  echo "worst P95=${LEGIT_P95_ATT:-?} ms   worst P99=${LEGIT_P99_ATT:-?} ms   (worst moment during the attack, worst of all legit IPs)"
  echo '```'
  echo; echo "## Rate limiter (whole run, counted by the proxy)"; echo '```'
  echo "legit requests limited (429, wrongly limited):  ${LEGIT_429:-?} of ${LEGIT_SEEN:-?}"
  echo "attack requests limited (429):                  ${ATT_429:-?} of ${ATT_SEEN:-?}"
  echo "attack requests that passed the limit:          ${ATT_PASSED:-?}"
  echo "k6 cross-check (attacker side): sent ${ATT_REQ:-?}, answered 200: ${ATT_OK:-?}"
  echo '```'
  echo; echo "## Legit users (whole run)"
  echo '```'
  echo "k6 end-of-test totals (exact):  $(k6_totals "$OUT/k6-legit.log")"
  echo "Prometheus (approximate):       ${LEGIT_REQ:-?} requests, ${LEGIT_FAIL:-?} failed"
  echo '```'
  echo "k6 summary of each legit pod (= one client IP):"; echo '```'
  per_pod "$OUT/k6-legit.log" "http_req_duration\.\.\."
  per_pod "$OUT/k6-legit.log" "http_req_failed\.\.\."
  echo '```'
  echo; echo "## Attack (k6)"; echo '```'
  if [ "$EXP" = exp3a ]; then
    per_pod "$OUT/k6-attack.log" "http_req_duration\.\.\."
    per_pod "$OUT/k6-attack.log" "http_req_failed\.\.\."
    per_pod "$OUT/k6-attack.log" "dropped_iterations"
  else
    echo "$ATTACK_PODS attacker pods, k6 totals: $(k6_totals "$OUT/k6-attack.log")"
    echo "(per-pod k6 summaries are in k6-attack.log)"
  fi
  echo '```'
} > "$OUT/summary.md"
rm -f "$OUT"/.warmup "$OUT"/.legit "$OUT"/.attack

python3 analysis/plot_run.py "$OUT" 2>/dev/null || echo "(chart skipped: python3/matplotlib not available)"

kubectl -n loadgen delete jobs -l app=k6 --ignore-not-found >/dev/null 2>&1 || true
kubectl -n $NS delete hpa $DEP --ignore-not-found >/dev/null
# rate limit off again for the other experiments
kubectl -n $NS set env deploy/$GW -c proxy RATE_LIMIT_RPS=0 >/dev/null
log "DONE. Results:"
cat "$OUT/summary.md"
echo; echo "Folder: $OUT    (next: make diagnose)"
