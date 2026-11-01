# set -euo pipefail

# ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# cd "$ROOT"
# EXP="${1:-}"
# NOISE="${NOISE:-0.10}"
# COOLDOWN="${COOLDOWN:-480}"
# NS=bookinfo
# DEP=productpage-v1

# log() { printf '\n\033[1;34m[%s] %s\033[0m\n' "$(date +%H:%M:%S)" "$*"; }
# die() { printf '\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }

# # --------------------------------------------------------------------------
# # Experiment definitions (one place to change the plan)
# #   HPA          naive = total traffic, legit = legit-only
# #   BLOCK        proxy drops traffic it labels "attack"
# #   LEGIT_ARGS   legit users (k6 users-normal.js)
# #   ATTACK_ARGS  attack (k6 attack-http-flood.js); empty = no attack
# #   ATTACK_DELAY seconds after legit start before the attack starts
# # --------------------------------------------------------------------------
# NOISE_FP=0; NOISE_FN=0; ATTACK_ARGS=""; ATTACK_DELAY=60
# case "$EXP" in
#   exp1)
#     TITLE="Exp 1 - Baseline (legit traffic only)"
#     HPA=naive; BLOCK=false
#     LEGIT_ARGS="RATE=400 DURATION=5m MAXVU=1000 PREALLOC=400" ;;
#   exp2)
#     TITLE="Exp 2 - Naive HPA under attack"
#     HPA=naive; BLOCK=false
#     LEGIT_ARGS="RATE=30 DURATION=12m"
#     ATTACK_ARGS="RATE=600 DURATION=5m RAMP=180" ;;
#   exp3)
#     TITLE="Exp 3 - Perfect detector (block attack, scale on legit)"
#     HPA=legit; BLOCK=true
#     LEGIT_ARGS="RATE=30 DURATION=12m"
#     ATTACK_ARGS="RATE=600 DURATION=5m RAMP=180" ;;
#   exp4)
#     TITLE="Exp 4 - Imperfect detector (error rate $NOISE)"
#     HPA=legit; BLOCK=true; NOISE_FP="$NOISE"; NOISE_FN="$NOISE"
#     LEGIT_ARGS="RATE=30 DURATION=12m"
#     ATTACK_ARGS="RATE=600 DURATION=5m RAMP=180" ;;
#   exp5|exp6a|exp6b)
#     die "$EXP is not built yet (LUCID / rate-limit mode come after Exp 4)." ;;
#   *)
#     die "usage: $0 exp1|exp2|exp3|exp4" ;;
# esac

# RUN="$EXP"; [ "$EXP" = exp4 ] && RUN="exp4-noise$(awk "BEGIN{printf \"%d\", $NOISE*100}")"
# OUT="experiments/results/${RUN}-$(date +%Y%m%d-%H%M%S)"
# mkdir -p "$OUT"
# EVENTS="$OUT/events.csv"; echo "epoch,event" > "$EVENTS"
# event() { echo "$(date +%s),$1" >> "$EVENTS"; log "$1"; }

# cat > "$OUT/config.txt" <<CFG
# experiment: $TITLE
# hpa: $HPA   block_attack: $BLOCK   noise_fp: $NOISE_FP   noise_fn: $NOISE_FN
# legit:  $LEGIT_ARGS
# attack: ${ATTACK_ARGS:-none} (starts ${ATTACK_DELAY}s after legit)
# started: $(date)
# CFG
# log "$TITLE  ->  results in $OUT"

# # --------------------------------------------------------------------------
# # 1. Preflight + reset
# # --------------------------------------------------------------------------
# kubectl get nodes >/dev/null 2>&1 || die "cluster not reachable. Run: make lab"
# if ! kubectl -n $NS get deploy $DEP -o jsonpath='{.spec.template.spec.containers[*].name}' | grep -qw proxy; then
#   log "Proxy sidecar not on - turning it on"
#   ./k8s/sidecar/sidecar.sh on
# fi

# log "Reset: stop load, remove HPA, configure proxy, scale to 1"
# kubectl -n loadgen delete jobs -l app=k6 --ignore-not-found >/dev/null 2>&1 || true
# kubectl -n $NS delete hpa productpage --ignore-not-found >/dev/null
# kubectl -n $NS set env deploy/$DEP -c proxy \
#   BLOCK_ATTACK="$BLOCK" NOISE_FP="$NOISE_FP" NOISE_FN="$NOISE_FN" >/dev/null
# kubectl -n $NS scale deploy/$DEP --replicas=1 >/dev/null
# kubectl -n $NS rollout status deploy/$DEP --timeout=5m >/dev/null
# for _ in $(seq 1 60); do
#   r=$(kubectl -n $NS get deploy $DEP -o jsonpath='{.status.replicas}')
#   ready=$(kubectl -n $NS get deploy $DEP -o jsonpath='{.status.readyReplicas}')
#   [ "$r" = "1" ] && [ "$ready" = "1" ] && break
#   sleep 5
# done

# # --------------------------------------------------------------------------
# # 2. Warm-up + HPA (metric must be a number before the run starts)
# # --------------------------------------------------------------------------
# log "Warm-up (60 s light legit traffic) and attach HPA ($HPA)"
# K6_DETACH="$OUT/.warmup" ./loadgen/run-k6.sh users-normal.js legit-load RATE=30 DURATION=60s >/dev/null
# if [ "$HPA" = naive ]; then HPA_FILE=k8s/autoscaling/hpa-naive.yaml; else HPA_FILE=k8s/autoscaling/hpa-legit-rps.yaml; fi
# kubectl apply -f "$HPA_FILE" >/dev/null
# ok=""
# for _ in $(seq 1 36); do
#   v=$(kubectl -n $NS get hpa productpage -o jsonpath='{.status.currentMetrics[0].pods.current.averageValue}' 2>/dev/null || true)
#   if [ -n "$v" ]; then ok=1; break; fi
#   sleep 5
# done
# [ -n "$ok" ] || die "HPA metric still <unknown> after 3 min. Check: make metric-check / adapter logs."
# echo "HPA sees metric: $v"
# # let the warm-up finish so the run starts from a quiet baseline
# wj=$(cat "$OUT/.warmup")
# kubectl -n loadgen wait --for=condition=complete "job/$wj" --timeout=180s >/dev/null 2>&1 || true
# sleep 20

# # --------------------------------------------------------------------------
# # 3. Recorder (every 5 s): replicas, ready, HPA metric
# # --------------------------------------------------------------------------
# REC="$OUT/replicas.csv"
# echo "epoch,replicas,ready,hpa_metric" > "$REC"
# (
#   while true; do
#     line=$(kubectl -n $NS get deploy $DEP -o jsonpath='{.status.replicas},{.status.readyReplicas}' 2>/dev/null || echo ",")
#     m=$(kubectl -n $NS get hpa productpage -o jsonpath='{.status.currentMetrics[0].pods.current.averageValue}' 2>/dev/null || true)
#     echo "$(date +%s),$line,$m" >> "$REC"
#     sleep 5
#   done
# ) &
# REC_PID=$!
# trap 'kill $REC_PID 2>/dev/null || true' EXIT

# # --------------------------------------------------------------------------
# # 4. Traffic
# # --------------------------------------------------------------------------
# T0=$(date +%s)
# event "legit traffic start ($LEGIT_ARGS)"
# # shellcheck disable=SC2086
# K6_DETACH="$OUT/.legit" ./loadgen/run-k6.sh users-normal.js legit-load $LEGIT_ARGS >/dev/null
# JOBS="$(cat "$OUT/.legit")"
# if [ -n "$ATTACK_ARGS" ]; then
#   sleep "$ATTACK_DELAY"
#   event "attack start ($ATTACK_ARGS)"
#   # shellcheck disable=SC2086
#   K6_DETACH="$OUT/.attack" ./loadgen/run-k6.sh attack-http-flood.js attack-load $ATTACK_ARGS >/dev/null
#   JOBS="$JOBS $(cat "$OUT/.attack")"
# fi

# log "Running... watch live in another terminal with:  make watch"
# for j in $JOBS; do
#   while true; do
#     s=$(kubectl -n loadgen get job "$j" -o jsonpath='{.status.succeeded}{"/"}{.status.failed}' 2>/dev/null || echo "/")
#     case "$s" in 1/*|*/1) break ;; esac
#     printf '\r  %s  replicas=%s   ' "$(date +%H:%M:%S)" "$(kubectl -n $NS get deploy $DEP -o jsonpath='{.status.replicas}')"
#     sleep 10
#   done
#   echo
#   case "$j" in *attack*) event "attack finished" ; kubectl -n loadgen logs "job/$j" > "$OUT/k6-attack.log" 2>&1 || true ;;
#                *)        event "legit traffic finished"; kubectl -n loadgen logs "job/$j" > "$OUT/k6-legit.log" 2>&1 || true ;;
#   esac
# done

# # --------------------------------------------------------------------------
# # 5. Cool-down: keep recording until back to 1 pod (or COOLDOWN seconds)
# # --------------------------------------------------------------------------
# log "Cool-down: waiting for scale-down to 1 pod (max ${COOLDOWN}s)"
# end=$(( $(date +%s) + COOLDOWN ))
# while [ "$(date +%s)" -lt "$end" ]; do
#   r=$(kubectl -n $NS get deploy $DEP -o jsonpath='{.status.replicas}')
#   printf '\r  %s  replicas=%s   ' "$(date +%H:%M:%S)" "$r"
#   [ "$r" = "1" ] && break
#   sleep 10
# done
# echo
# sleep 10
# event "run end"
# kill $REC_PID 2>/dev/null || true
# T1=$(date +%s)

# # --------------------------------------------------------------------------
# # 6. Export Prometheus series for the run window (via the API server proxy)
# # --------------------------------------------------------------------------
# log "Exporting Prometheus data"
# PROM="/api/v1/namespaces/monitoring/services/kps-prometheus:9090/proxy/api/v1/query_range"
# prom() { # name query
#   local q; q=$(python3 -c 'import sys,urllib.parse;print(urllib.parse.quote(sys.argv[1]))' "$2" 2>/dev/null) || return 0
#   kubectl get --raw "${PROM}?query=${q}&start=${T0}&end=${T1}&step=5" > "$OUT/prom-$1.json" 2>/dev/null || true
# }
# prom traffic_by_verdict 'sum(rate(proxy_requests_total{namespace="bookinfo"}[30s])) by (verdict)'
# prom replicas           'kube_deployment_status_replicas{namespace="bookinfo",deployment="productpage-v1"}'
# prom cpu_by_pod         'sum(rate(container_cpu_usage_seconds_total{namespace="bookinfo",container!="",container!="POD"}[1m])) by (pod)'
# prom legit_p95_ms       'max(k6_http_req_duration_p95{traffic="legit"}) * 1000'

# # --------------------------------------------------------------------------
# # 7. Summary
# # --------------------------------------------------------------------------
# pick() { grep -m1 "$2" "$1" 2>/dev/null | sed 's/^ *//' || true; }
# summary_block() { awk '/THRESHOLDS|TOTAL RESULTS/{p=1} p' "$1" 2>/dev/null | grep -v "^running\|^time=" || true; }
# STATS=$(awk -F, -v t0="$T0" 'NR>1 && $2!="" {
#     n++; s+=$2; if ($2>max) {max=$2; tmax=$1-t0}; extra+=($2-1) }
#   END { printf "max_replicas=%d\ntime_to_max_s=%d\npod_minutes=%.1f\nextra_pod_minutes=%.1f\n", max, tmax, s*5/60, extra*5/60 }' "$REC")

# {
#   echo "# $TITLE"
#   echo; echo '```'; cat "$OUT/config.txt"; echo '```'
#   echo; echo "## Scaling"; echo '```'; echo "$STATS"; echo '```'
#   echo; echo "## Events"; echo '```'; awk -F, -v t0="$T0" 'NR>1{printf "+%4ds  %s\n", $1-t0, $2}' "$EVENTS"; echo '```'
#   echo; echo "## Legit users (k6)"; echo '```'
#   pick "$OUT/k6-legit.log" "http_req_duration\.\.\."; pick "$OUT/k6-legit.log" "http_req_failed\.\.\."
#   pick "$OUT/k6-legit.log" "http_reqs\.\.\."; pick "$OUT/k6-legit.log" "dropped_iterations"; echo '```'
#   if [ -f "$OUT/k6-attack.log" ]; then
#     echo; echo "## Attack (k6)"; echo '```'
#     pick "$OUT/k6-attack.log" "http_req_duration\.\.\."; pick "$OUT/k6-attack.log" "http_req_failed\.\.\."
#     pick "$OUT/k6-attack.log" "http_reqs\.\.\."; pick "$OUT/k6-attack.log" "dropped_iterations"; echo '```'
#   fi
# } > "$OUT/summary.md"
# summary_block "$OUT/k6-legit.log"  > "$OUT/k6-legit-summary.txt"
# [ -f "$OUT/k6-attack.log" ] && summary_block "$OUT/k6-attack.log" > "$OUT/k6-attack-summary.txt"
# rm -f "$OUT"/.warmup "$OUT"/.legit "$OUT"/.attack

# # chart (needs python3 + matplotlib; skipped otherwise)
# python3 analysis/plot_run.py "$OUT" 2>/dev/null || echo "(chart skipped: python3/matplotlib not available)"

# kubectl -n loadgen delete jobs -l app=k6 --ignore-not-found >/dev/null 2>&1 || true
# log "DONE. Results:"
# cat "$OUT/summary.md"
# echo; echo "Folder: $OUT"

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
EXP="${1:-}"
NOISE="${NOISE:-0.10}"
COOLDOWN="${COOLDOWN:-480}"
NS=bookinfo
DEP=productpage-v1

log() { printf '\n\033[1;34m[%s] %s\033[0m\n' "$(date +%H:%M:%S)" "$*"; }
die() { printf '\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }

# --------------------------------------------------------------------------
# Experiment definitions (one place to change the plan)
#   HPA          naive = total traffic, legit = legit-only
#   BLOCK        proxy drops traffic it labels "attack"
#   LEGIT_ARGS   legit users (k6 users-normal.js)
#   ATTACK_ARGS  attack (k6 attack-http-flood.js); empty = no attack
#   ATTACK_DELAY seconds after legit start before the attack starts
# --------------------------------------------------------------------------
NOISE_FP=0; NOISE_FN=0; ATTACK_ARGS=""; ATTACK_DELAY=60
case "$EXP" in
  exp1)
    TITLE="Exp 1 - Baseline (legit traffic only)"
    HPA=naive; BLOCK=false
    LEGIT_ARGS="RATE=400 DURATION=5m MAXVU=1000 PREALLOC=400" ;;
  exp2)
    TITLE="Exp 2 - Naive HPA under attack"
    HPA=naive; BLOCK=false
    LEGIT_ARGS="RATE=30 DURATION=12m"
    ATTACK_ARGS="RATE=600 DURATION=5m RAMP=180" ;;
  exp3)
    TITLE="Exp 3 - Perfect detector (block attack, scale on legit)"
    HPA=legit; BLOCK=true
    LEGIT_ARGS="RATE=30 DURATION=12m"
    ATTACK_ARGS="RATE=600 DURATION=5m RAMP=180" ;;
  exp4)
    TITLE="Exp 4 - Imperfect detector (error rate $NOISE)"
    HPA=legit; BLOCK=true; NOISE_FP="$NOISE"; NOISE_FN="$NOISE"
    LEGIT_ARGS="RATE=30 DURATION=12m"
    ATTACK_ARGS="RATE=600 DURATION=5m RAMP=180" ;;
  exp5|exp6a|exp6b)
    die "$EXP is not built yet (LUCID / rate-limit mode come after Exp 4)." ;;
  *)
    die "usage: $0 exp1|exp2|exp3|exp4" ;;
esac

RUN="$EXP"; [ "$EXP" = exp4 ] && RUN="exp4-noise$(awk "BEGIN{printf \"%d\", $NOISE*100}")"
OUT="experiments/results/${RUN}-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$OUT"
EVENTS="$OUT/events.csv"; echo "epoch,event" > "$EVENTS"
event() { echo "$(date +%s),$1" >> "$EVENTS"; log "$1"; }

cat > "$OUT/config.txt" <<CFG
experiment: $TITLE
hpa: $HPA   block_attack: $BLOCK   noise_fp: $NOISE_FP   noise_fn: $NOISE_FN
legit:  $LEGIT_ARGS
attack: ${ATTACK_ARGS:-none} (starts ${ATTACK_DELAY}s after legit)
started: $(date)
CFG
log "$TITLE  ->  results in $OUT"

# --------------------------------------------------------------------------
# 1. Preflight + reset
# --------------------------------------------------------------------------
kubectl get nodes >/dev/null 2>&1 || die "cluster not reachable. Run: make lab"
if ! kubectl -n $NS get deploy $DEP -o jsonpath='{.spec.template.spec.containers[*].name}' | grep -qw proxy; then
  log "Proxy sidecar not on - turning it on"
  ./k8s/sidecar/sidecar.sh on
fi

log "Reset: stop load, remove HPA, configure proxy, scale to 1"
kubectl -n loadgen delete jobs -l app=k6 --ignore-not-found >/dev/null 2>&1 || true
kubectl -n $NS delete hpa productpage --ignore-not-found >/dev/null
kubectl -n $NS set env deploy/$DEP -c proxy \
  BLOCK_ATTACK="$BLOCK" NOISE_FP="$NOISE_FP" NOISE_FN="$NOISE_FN" >/dev/null
kubectl -n $NS scale deploy/$DEP --replicas=1 >/dev/null
kubectl -n $NS rollout status deploy/$DEP --timeout=5m >/dev/null
for _ in $(seq 1 60); do
  r=$(kubectl -n $NS get deploy $DEP -o jsonpath='{.status.replicas}')
  ready=$(kubectl -n $NS get deploy $DEP -o jsonpath='{.status.readyReplicas}')
  [ "$r" = "1" ] && [ "$ready" = "1" ] && break
  sleep 5
done

# --------------------------------------------------------------------------
# 2. Warm-up + HPA (metric must be a number before the run starts)
# --------------------------------------------------------------------------
log "Warm-up (60 s light legit traffic) and attach HPA ($HPA)"
K6_DETACH="$OUT/.warmup" ./loadgen/run-k6.sh users-normal.js legit-load RATE=30 DURATION=60s >/dev/null
if [ "$HPA" = naive ]; then HPA_FILE=k8s/autoscaling/hpa-naive.yaml; else HPA_FILE=k8s/autoscaling/hpa-legit-rps.yaml; fi
kubectl apply -f "$HPA_FILE" >/dev/null
ok=""
for _ in $(seq 1 36); do
  v=$(kubectl -n $NS get hpa productpage -o jsonpath='{.status.currentMetrics[0].pods.current.averageValue}' 2>/dev/null || true)
  if [ -n "$v" ]; then ok=1; break; fi
  sleep 5
done
[ -n "$ok" ] || die "HPA metric still <unknown> after 3 min. Check: make metric-check / adapter logs."
echo "HPA sees metric: $v"
# let the warm-up finish so the run starts from a quiet baseline
wj=$(cat "$OUT/.warmup")
kubectl -n loadgen wait --for=condition=complete "job/$wj" --timeout=180s >/dev/null 2>&1 || true
sleep 20

# --------------------------------------------------------------------------
# 3. Recorder (every 5 s): replicas, ready, HPA metric
# --------------------------------------------------------------------------
REC="$OUT/replicas.csv"
echo "epoch,replicas,ready,hpa_metric" > "$REC"
(
  while true; do
    line=$(kubectl -n $NS get deploy $DEP -o jsonpath='{.status.replicas},{.status.readyReplicas}' 2>/dev/null || echo ",")
    m=$(kubectl -n $NS get hpa productpage -o jsonpath='{.status.currentMetrics[0].pods.current.averageValue}' 2>/dev/null || true)
    echo "$(date +%s),$line,$m" >> "$REC"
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
K6_DETACH="$OUT/.legit" ./loadgen/run-k6.sh users-normal.js legit-load $LEGIT_ARGS >/dev/null
JOBS="$(cat "$OUT/.legit")"
if [ -n "$ATTACK_ARGS" ]; then
  sleep "$ATTACK_DELAY"
  event "attack start ($ATTACK_ARGS)"
  # shellcheck disable=SC2086
  K6_DETACH="$OUT/.attack" ./loadgen/run-k6.sh attack-http-flood.js attack-load $ATTACK_ARGS >/dev/null
  JOBS="$JOBS $(cat "$OUT/.attack")"
fi

log "Running... watch live in another terminal with:  make watch"
# Poll all jobs together so each "finished" event gets its real time.
PENDING="$JOBS"
while [ -n "$PENDING" ]; do
  STILL=""
  for j in $PENDING; do
    s=$(kubectl -n loadgen get job "$j" -o jsonpath='{.status.succeeded}{"/"}{.status.failed}' 2>/dev/null || echo "/")
    case "$s" in
      1/*|*/1)
        echo
        case "$j" in
          *attack*) event "attack finished"
                    kubectl -n loadgen logs "job/$j" > "$OUT/k6-attack.log" 2>&1 || true ;;
          *)        event "legit traffic finished"
                    kubectl -n loadgen logs "job/$j" > "$OUT/k6-legit.log" 2>&1 || true ;;
        esac ;;
      *) STILL="$STILL $j" ;;
    esac
  done
  PENDING="${STILL# }"
  [ -n "$PENDING" ] || break
  printf '\r  %s  replicas=%s   ' "$(date +%H:%M:%S)" "$(kubectl -n $NS get deploy $DEP -o jsonpath='{.status.replicas}')"
  sleep 10
done
echo

# --------------------------------------------------------------------------
# 5. Cool-down: keep recording until back to 1 pod (or COOLDOWN seconds)
# --------------------------------------------------------------------------
log "Cool-down: waiting for scale-down to 1 pod (max ${COOLDOWN}s)"
end=$(( $(date +%s) + COOLDOWN ))
while [ "$(date +%s)" -lt "$end" ]; do
  r=$(kubectl -n $NS get deploy $DEP -o jsonpath='{.status.replicas}')
  printf '\r  %s  replicas=%s   ' "$(date +%H:%M:%S)" "$r"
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
prom traffic_by_verdict 'sum(rate(proxy_requests_total{namespace="bookinfo"}[30s])) by (verdict)'
prom replicas           'kube_deployment_status_replicas{namespace="bookinfo",deployment="productpage-v1"}'
prom cpu_by_pod         'sum(rate(container_cpu_usage_seconds_total{namespace="bookinfo",container!="",container!="POD"}[1m])) by (pod)'
prom legit_p95_ms       'max(k6_http_req_duration_p95{traffic="legit"}) * 1000'

# --------------------------------------------------------------------------
# 7. Summary
# --------------------------------------------------------------------------
pick() { grep -m1 "$2" "$1" 2>/dev/null | sed 's/^ *//' || true; }
summary_block() { awk '/THRESHOLDS|TOTAL RESULTS/{p=1} p' "$1" 2>/dev/null | grep -v "^running\|^time=" || true; }
TA=$(awk -F, '/attack start/{print $1; exit}' "$EVENTS"); TA=${TA:-$T0}
STATS=$(awk -F, -v t0="$T0" -v ta="$TA" 'NR>1 && $2!="" {
    n++; s+=$2; if ($2>max) {max=$2; tmax=$1-t0; tmaxa=$1-ta}; extra+=($2-1) }
  END { printf "max_replicas=%d\ntime_to_max_s=%d   (from run start)\ntime_to_max_after_attack_s=%d\npod_minutes=%.1f\nextra_pod_minutes=%.1f   (pods above 1)\n", max, tmax, tmaxa, s*5/60, extra*5/60 }' "$REC")

{
  echo "# $TITLE"
  echo; echo '```'; cat "$OUT/config.txt"; echo '```'
  echo; echo "## Scaling"; echo '```'; echo "$STATS"; echo '```'
  echo; echo "## Events"; echo '```'; awk -F, -v t0="$T0" 'NR>1{printf "+%4ds  %s\n", $1-t0, $2}' "$EVENTS"; echo '```'
  echo; echo "## Legit users (k6)"; echo '```'
  pick "$OUT/k6-legit.log" "http_req_duration\.\.\."; pick "$OUT/k6-legit.log" "http_req_failed\.\.\."
  pick "$OUT/k6-legit.log" "http_reqs\.\.\."; pick "$OUT/k6-legit.log" "dropped_iterations"; echo '```'
  if [ -f "$OUT/k6-attack.log" ]; then
    echo; echo "## Attack (k6)"; echo '```'
    pick "$OUT/k6-attack.log" "http_req_duration\.\.\."; pick "$OUT/k6-attack.log" "http_req_failed\.\.\."
    pick "$OUT/k6-attack.log" "http_reqs\.\.\."; pick "$OUT/k6-attack.log" "dropped_iterations"; echo '```'
  fi
} > "$OUT/summary.md"
summary_block "$OUT/k6-legit.log"  > "$OUT/k6-legit-summary.txt"
[ -f "$OUT/k6-attack.log" ] && summary_block "$OUT/k6-attack.log" > "$OUT/k6-attack-summary.txt"
rm -f "$OUT"/.warmup "$OUT"/.legit "$OUT"/.attack

# chart (needs python3 + matplotlib; skipped otherwise)
python3 analysis/plot_run.py "$OUT" 2>/dev/null || echo "(chart skipped: python3/matplotlib not available)"

kubectl -n loadgen delete jobs -l app=k6 --ignore-not-found >/dev/null 2>&1 || true
log "DONE. Results:"
cat "$OUT/summary.md"
echo; echo "Folder: $OUT"
