#!/usr/bin/env bash
# Calibrate ONE SeatSurge service: how many req/s can a single pod handle?
#
#   experiments/ss-calibrate.sh event        (make calibrate SVC=event)
#
# What it does:
#   1. fixes the service at 1 replica (no HPA allowed during calibration)
#   2. runs loadgen/k6/ss-calibrate.js on the legit-load node (stepped req/s)
#   3. every 10 s records CPU of all SeatSurge pods (kubectl top)
#   4. prints the k6 table (latency per step) + average CPU per step
# Results: experiments/results/calib-<svc>-<timestamp>/
#   summary.md  k6.log  cpu.csv
#
# Optional: LEVELS=20,40,80 STEP=45 WARMUP=30 PROFILE=users experiments/ss-calibrate.sh event
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

log() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
die() { printf '\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }

NS=seatsurge
SVC="${1:-event}"
case "$SVC" in
  event) DEPLOY=event-service; PROFILE="${PROFILE:-browse}" ;;   # PROFILE=users -> full Exp mix
  *) die "unknown service '$SVC' (supported: event; user and booking come next)" ;;
esac

LEVELS="${LEVELS:-20,40,80,120,160,200,300,400}"
STEP="${STEP:-45}"
WARMUP="${WARMUP:-30}"
N_LEVELS=$(echo "$LEVELS" | tr ',' '\n' | wc -l | tr -d ' ')
TOTAL=$(( WARMUP + N_LEVELS * STEP ))

# --- 1. checks + fixed 1 replica ---------------------------------------------
kubectl -n "$NS" get deploy "$DEPLOY" >/dev/null 2>&1 || die "SeatSurge is not deployed. Run: make up"
if [ -n "$(kubectl -n "$NS" get hpa -o name 2>/dev/null)" ]; then
  die "an HPA exists in namespace $NS. Calibration needs a fixed 1 replica - remove it first."
fi

log "Fixing $DEPLOY at 1 replica"
kubectl -n "$NS" scale deploy/"$DEPLOY" --replicas=1 >/dev/null
kubectl -n "$NS" rollout status deploy/"$DEPLOY" --timeout=180s
CPU_LIMIT=$(kubectl -n "$NS" get deploy "$DEPLOY" \
  -o jsonpath='{.spec.template.spec.containers[0].resources.limits.cpu}')
echo "  CPU limit of one $DEPLOY pod: ${CPU_LIMIT:-none}"

OUT="experiments/results/calib-$SVC${RESULT_SUFFIX:-}-$(date +%Y%m%d-%H%M%S)"   # RESULT_SUFFIX=-gke in the cloud
mkdir -p "$OUT"

# --- 2. start k6 ----------------------------------------------------------------
log "Starting calibration: levels $LEVELS req/s, ${STEP}s each (about $(( TOTAL / 60 + 1 )) min)"
K6_DETACH="$OUT/job.txt" ./loadgen/run-k6.sh ss-calibrate.js legit-load \
  "PROFILE=$PROFILE" "LEVELS=$LEVELS" "STEP=$STEP" "WARMUP=$WARMUP"
JOB=$(cat "$OUT/job.txt")
kubectl -n loadgen wait --for=condition=ready pod -l job-name="$JOB" --timeout=180s >/dev/null
T0=$(date +%s)
# start/end times, so experiments/ss-diagnose.py works on calibration runs too
printf 'epoch,event\n%s,calibration start\n' "$T0" > "$OUT/events.csv"

# --- 3. sample CPU every 10 s until k6 finishes ----------------------------------
echo "elapsed_s,pod,cpu_m,mem_mi" > "$OUT/cpu.csv"
while :; do
  EL=$(( $(date +%s) - T0 ))
  kubectl top pod -n "$NS" --no-headers 2>/dev/null \
    | awk -v t="$EL" '{ gsub("m","",$2); gsub("Mi","",$3); print t "," $1 "," $2 "," $3 }' \
    >> "$OUT/cpu.csv" || true
  NOW_CPU=$(awk -F, -v t="$EL" -v d="$DEPLOY" '$1==t && index($2,d)==1 {print $3 "m"}' "$OUT/cpu.csv" | head -1)
  printf '\r  %4ss / %ss   %s CPU: %-8s' "$EL" "$TOTAL" "$DEPLOY" "${NOW_CPU:--}"

  DONE=$(kubectl -n loadgen get job "$JOB" -o jsonpath='{.status.succeeded}{.status.failed}' 2>/dev/null || true)
  [ -n "$DONE" ] && break
  sleep 10
done
echo

echo "$(date +%s),calibration end" >> "$OUT/events.csv"

# --- 4. results --------------------------------------------------------------------
kubectl -n loadgen logs "job/$JOB" > "$OUT/k6.log" 2>&1 || true

# Average CPU per step and per workload. Only the 2nd half of each step is used,
# because kubectl top lags ~15-30 s behind the real load.
CPU_TABLE=$(awk -F, -v levels="$LEVELS" -v step="$STEP" -v warm="$WARMUP" '
  BEGIN { n = split(levels, L, ",") }
  NR == 1 { next }
  {
    el = $1; if (el < warm) next
    i = int((el - warm) / step) + 1; if (i > n) next
    if ((el - warm) - (i - 1) * step < step / 2) next
    w = $2; sub(/-[a-z0-9]+-[a-z0-9]+$/, "", w); sub(/-[0-9]+$/, "", w)
    cpu[i, w] += $3; seen[w] = 1
    if (!((i, el) in samp)) { samp[i, el] = 1; ns[i]++ }
  }
  END {
    printf "  req/s"; for (w in seen) printf "  %16s", w; printf "\n"
    for (i = 1; i <= n; i++) {
      printf "  %5s", L[i]
      for (w in seen) printf "  %14.0fm ", (ns[i] ? cpu[i, w] / ns[i] : 0)
      printf "\n"
    }
  }' "$OUT/cpu.csv")

K6_TABLE=$(sed -n '/=== CALIBRATION/,/=== END ===/p' "$OUT/k6.log")
[ -n "$K6_TABLE" ] || K6_TABLE="(no table found - see $OUT/k6.log)"

{
  echo "# Calibration: $DEPLOY ($(date -u +%Y-%m-%dT%H:%M:%SZ))"
  echo
  echo "1 replica, CPU limit ${CPU_LIMIT:-none}, k6 profile '$PROFILE', job $JOB"
  echo
  echo '```'
  echo "$K6_TABLE"
  echo
  echo "Average CPU per step (millicores, 2nd half of each step):"
  echo "$CPU_TABLE"
  echo '```'
} > "$OUT/summary.md"

log "Result"
echo "$K6_TABLE"
echo "Average CPU per step (millicores; 1000m = 1 full CPU):"
echo "$CPU_TABLE"
echo
echo "Saved: $OUT/summary.md"
