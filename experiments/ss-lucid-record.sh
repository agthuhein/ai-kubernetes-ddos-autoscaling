#!/usr/bin/env bash
# SeatSurge LUCID data - RECORD labelled traffic for training and testing
# (used to adapt the model for Exp 5; this script only records, it measures nothing).
#
#   experiments/ss-lucid-record.sh <scenario>        (make lucid-record SCEN=<scenario>)
#
# Scenarios (all: legit = LEGIT_PODS IPs, together 100 req/s, 8 min;
#            attack = from 60 s, 0 -> 800 req/s over 3 min, holds 2 min):
#   train          concentrated flood (1 IP), proxy count only, naive HPA  -> attack as it looks when NOT blocked
#   train-blocked  concentrated flood (1 IP), proxy blocks it (403)         -> attack as it looks when blocked
#   test-a         same as train, a new recording                           -> offline test, same attack shape
#   test-b         distributed flood (32 IPs x 25 req/s), count only        -> offline test, NEW attack shape
#   test-c         like test-a, but LOIC-like: a NEW connection per request (ss-attack-flood-noreuse.js)
#   test-d         like test-b, but LOIC-like: a NEW connection per request (ss-attack-flood-noreuse.js)
#   CLEAN training data (bias audit, 6 Dec 2026; training only, never used for testing):
#   train-clean    concentrated flood (1 IP) with the SAME REQUEST MIX as the legit users
#                  (ss-attack-flood-mixed.js), count only, naive HPA -> only flood behaviour differs
#   train-surge    NO attack: legit surge 100 -> 500 req/s in 60 s, hold 240 s, down in 60 s,
#                  naive HPA -> "busy but legit" (a different surge than the Exp 6 test: faster, lower)
#
# How: a temporary capture container (tcpdump) is attached to the running
# gateway pod with "kubectl debug". It shares the pod's network, so it sees the
# packets between the clients and the detector proxy (port 8080) with the real
# client IPs. 30-gateway.yaml is not changed; the capture container disappears
# with the next gateway restart.
#
# Labels for training come from the IP ranges (attack-load node = attack). They
# are saved in labels.env next to the capture. LUCID itself never sees them.
#
# Output: experiments/lucid-data/<scenario>-<time>/   (GKE: experiments/lucid-data-gke/...)
#   capture.pcap.gz  labels.env  events.csv  config.txt  capture.log  k6-*.log  summary.md
#
# Env: EVENT_TARGET=200  ATTACK_X=4  LEGIT_PODS=5  ATTACK_PODS=32  SNAPLEN=192
# Needs: make lucid-image  (capture image in the kind cluster)
# LAB USE ONLY: all traffic stays inside the local kind cluster.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
SCEN="${1:-}"
T="${EVENT_TARGET:-200}"
ATTACK_X="${ATTACK_X:-4}"
LEGIT_PODS="${LEGIT_PODS:-5}"
ATTACK_PODS="${ATTACK_PODS:-32}"
SNAPLEN="${SNAPLEN:-192}"          # bytes kept per packet: all headers + start of the HTTP line
NS=seatsurge
DEP=event-service
GW=gateway
IMG="${IMAGE_PREFIX:-}lucid-sidecar:v1"   # GKE: from Artifact Registry
CAP="lucid-cap-$(date +%H%M%S)"    # name of the temporary capture container

log() { printf '\n\033[1;34m[%s] %s\033[0m\n' "$(date +%H:%M:%S)" "$*"; }
die() { printf '\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }

LEGIT_TOTAL=$(( T / 2 ))
LEGIT_PER_POD=$(( LEGIT_TOTAL / LEGIT_PODS ))
ATTACK_TOTAL=$(( T * ATTACK_X ))
case "$SCEN" in
  train|test-a)  SHAPE=concentrated; BLOCK=false; HPA=naive ;;
  train-blocked) SHAPE=concentrated; BLOCK=true;  HPA=legit ;;
  test-b)        SHAPE=distributed;  BLOCK=false; HPA=naive ;;
  test-c)        SHAPE=concentrated; BLOCK=false; HPA=naive ;;
  test-d)        SHAPE=distributed;  BLOCK=false; HPA=naive ;;
  train-clean)   SHAPE=concentrated; BLOCK=false; HPA=naive ;;
  train-surge)   SHAPE=none;         BLOCK=false; HPA=naive ;;
  *) die "usage: $0 train|train-blocked|test-a|test-b|test-c|test-d|train-clean|train-surge" ;;
esac
case "$SCEN" in
  test-c|test-d) ATTACK_SCRIPT=ss-attack-flood-noreuse.js ;;   # LOIC-like: no keep-alive
  train-clean)   ATTACK_SCRIPT=ss-attack-flood-mixed.js ;;     # same request mix as legit users
  train-surge)   ATTACK_SCRIPT=none ;;
  *)             ATTACK_SCRIPT=ss-attack-flood.js ;;
esac
if [ "$SHAPE" = none ]; then
  ATTACK_PER_POD=0; ATTACK_DESC="none"
elif [ "$SHAPE" = concentrated ]; then
  ATTACK_PER_POD=$ATTACK_TOTAL; ATTACK_DESC="1 pod (1 IP) x $ATTACK_TOTAL req/s"
else
  ATTACK_PER_POD=$(( ATTACK_TOTAL / ATTACK_PODS )); ATTACK_DESC="$ATTACK_PODS pods (IPs) x $ATTACK_PER_POD req/s"
fi
LEGIT_HOLD=480
LEGIT_ARGS="RATE=$LEGIT_PER_POD HOLD=$LEGIT_HOLD MAXVU=200"
LEGIT_DESC="$LEGIT_TOTAL req/s"
if [ "$SHAPE" = none ]; then   # train-surge: 100 -> 500 req/s (T/2 -> 5T/2) from LEGIT_PODS IPs
  LEGIT_ARGS="BASE=$LEGIT_PER_POD RATE=$(( T * 5 / 2 / LEGIT_PODS )) RAMP_UP=60 HOLD=240 RAMP_DOWN=60 MAXVU=200"
  LEGIT_DESC="surge $LEGIT_TOTAL -> $(( T * 5 / 2 )) req/s"
fi
ATTACK_ARGS="RATE=$ATTACK_PER_POD RAMP=180 DURATION=300"
ATTACK_DELAY=60

OUT="experiments/lucid-data${RESULT_SUFFIX:-}/${SCEN}-$(date +%Y%m%d-%H%M%S)"   # RESULT_SUFFIX=-gke in the cloud
mkdir -p "$OUT"
EVENTS="$OUT/events.csv"; echo "epoch,event" > "$EVENTS"
event() { echo "$(date +%s),$1" >> "$EVENTS"; log "$1"; }

# --------------------------------------------------------------------------
# 1. Preflight
# --------------------------------------------------------------------------
kubectl get nodes >/dev/null 2>&1 || die "cluster not reachable. Run: make up"
kubectl -n $NS get deploy $DEP $GW >/dev/null 2>&1 || die "SeatSurge not deployed. Run: make up"
APP_NODE=$(kubectl get nodes -l testbed/role=app -o jsonpath='{.items[0].metadata.name}')
[ -n "${IMAGE_PREFIX:-}" ] || docker exec "$APP_NODE" crictl images 2>/dev/null | grep -q 'lucid-sidecar' \
  || die "capture image not in the cluster. Run: make lucid-image"
cidr() { kubectl get nodes -l "testbed/role=$1" -o jsonpath='{.items[0].spec.podCIDR}'; }
ATTACK_CIDR=$(cidr attack-load); LEGIT_CIDR=$(cidr legit-load); APP_CIDR=$(cidr app)

cat > "$OUT/config.txt" <<CFG
recording: $SCEN   (LUCID training / test data)
proxy: block_attack=$BLOCK   hpa: $HPA (target $T req/s per pod)
legit:  ss-users.js $LEGIT_PODS pods x ($LEGIT_ARGS) = $LEGIT_DESC
attack: $([ "$SHAPE" = none ] && echo "none" || echo "$ATTACK_SCRIPT $ATTACK_DESC = $ATTACK_TOTAL req/s ($ATTACK_ARGS, starts ${ATTACK_DELAY}s after legit)")
capture: tcpdump on the gateway pod, client <-> proxy port 8080, snaplen $SNAPLEN
started: $(date)
CFG
log "Recording '$SCEN' ($SHAPE flood, block=$BLOCK)  ->  $OUT"

# --------------------------------------------------------------------------
# 2. Reset (same as the experiment runners)
# --------------------------------------------------------------------------
log "Reset: stop load, remove HPA, proxy block=$BLOCK (no rate limit, no noise), event-service -> 1 pod"
kubectl -n loadgen delete jobs -l app=k6 --ignore-not-found >/dev/null 2>&1 || true
kubectl -n $NS delete hpa $DEP --ignore-not-found >/dev/null
kubectl -n $NS set env deploy/$GW -c proxy BLOCK_ATTACK="$BLOCK" NOISE_FP=0 NOISE_FN=0 RATE_LIMIT_RPS=0 >/dev/null
# always start from a fresh gateway pod (also removes old capture containers)
kubectl -n $NS rollout restart deploy/$GW >/dev/null
kubectl -n $NS rollout status deploy/$GW --timeout=5m >/dev/null
kubectl -n $NS scale deploy/$DEP --replicas=1 >/dev/null
kubectl -n $NS rollout status deploy/$DEP --timeout=5m >/dev/null
for _ in $(seq 1 60); do   # wait until only 1 gateway pod and 1 event-service pod are left
  g=$(kubectl -n $NS get pod -l app=$GW -o name | wc -l | tr -d ' ')
  r=$(kubectl -n $NS get deploy $DEP -o jsonpath='{.status.replicas}')
  [ "$g" = 1 ] && [ "$r" = 1 ] && break
  sleep 5
done
sleep 10   # Nginx needs a few seconds to look up the pod addresses after a restart

sed "s/__TARGET__/$T/" "k8s/autoscaling/seatsurge/hpa-event-$HPA.yaml" | kubectl apply -f - >/dev/null
for _ in $(seq 1 36); do
  v=$(kubectl -n $NS get hpa $DEP -o jsonpath='{.status.currentMetrics[0].external.current.averageValue}' 2>/dev/null || true)
  [ -n "$v" ] && break
  sleep 5
done
[ -n "${v:-}" ] || die "HPA metric still <unknown> after 3 min. Check: make metric-check"

# --------------------------------------------------------------------------
# 3. Start the capture (temporary container in the gateway pod)
# --------------------------------------------------------------------------
POD=$(kubectl -n $NS get pod -l app=$GW -o jsonpath='{.items[0].metadata.name}')
GW_IP=$(kubectl -n $NS get pod "$POD" -o jsonpath='{.status.podIP}')
# Only client <-> proxy packets. (Nginx -> backend services also uses port
# 8080, but on the other pods' side; the filter excludes it.)
FILTER="(dst host $GW_IP and dst port 8080) or (src host $GW_IP and src port 8080)"
log "Start capture in pod $POD ($GW_IP): $FILTER"
kubectl -n $NS debug "$POD" -c "$CAP" --image="$IMG" --image-pull-policy=IfNotPresent \
  --profile=netadmin --attach=false --quiet -- sh -c "
    tcpdump -i eth0 -n -s $SNAPLEN -B 32768 -w /tmp/capture.pcap '$FILTER' 2>/tmp/tcpdump.log &
    echo \$! > /tmp/tcpdump.pid
    while [ ! -f /tmp/stop ]; do sleep 1; done" >/dev/null
cx() { kubectl -n $NS exec "$POD" -c "$CAP" -- sh -c "$1"; }
for i in $(seq 1 30); do
  cx 'kill -0 $(cat /tmp/tcpdump.pid) 2>/dev/null && test -f /tmp/capture.pcap' >/dev/null 2>&1 && break
  [ "$i" = 30 ] && die "capture did not start. Check: kubectl -n $NS describe pod $POD"
  sleep 2
done
echo "capture running"

# --------------------------------------------------------------------------
# 4. Traffic (same shape as Exp 3, shorter legit tail)
# --------------------------------------------------------------------------
job_done() {
  local c
  c=$(kubectl -n loadgen get job "$1" -o jsonpath='{range .status.conditions[*]}{.type}={.status} {end}' 2>/dev/null || true)
  case "$c" in *Complete=True*|*Failed=True*) return 0 ;; *) return 1 ;; esac
}
save_logs() { kubectl -n loadgen logs -l job-name="$1" --tail=-1 --prefix --max-log-requests=64 > "$2" 2>&1 || true; }

T0=$(date +%s)
if [ "$SHAPE" = none ]; then
  event "legit surge start ($LEGIT_PODS IPs - $LEGIT_DESC)"   # no comma: events.csv is comma-separated
else
  event "legit traffic start ($LEGIT_PODS IPs x $LEGIT_PER_POD req/s)"
fi
# shellcheck disable=SC2086
K6_DETACH="$OUT/.legit" ./loadgen/run-k6-multi.sh ss-users.js legit-load "$LEGIT_PODS" $LEGIT_ARGS >/dev/null
if [ "$SHAPE" = none ]; then
  : # no attack in this recording
else
sleep "$ATTACK_DELAY"
event "attack start ($ATTACK_DESC)"
fi
if [ "$SHAPE" = none ]; then
  :
elif [ "$SHAPE" = concentrated ]; then
  # shellcheck disable=SC2086
  K6_DETACH="$OUT/.attack" ./loadgen/run-k6.sh "$ATTACK_SCRIPT" attack-load $ATTACK_ARGS >/dev/null
else
  # shellcheck disable=SC2086
  K6_DETACH="$OUT/.attack" ./loadgen/run-k6-multi.sh "$ATTACK_SCRIPT" attack-load "$ATTACK_PODS" \
    $ATTACK_ARGS MAXVU=50 >/dev/null
fi
LEGIT_JOB=$(cat "$OUT/.legit"); ATTACK_JOB=$(cat "$OUT/.attack" 2>/dev/null || true)

ATTACK_RUNNING=1; [ "$SHAPE" = none ] && ATTACK_RUNNING=0
while :; do
  if [ "$ATTACK_RUNNING" = 1 ] && job_done "$ATTACK_JOB"; then
    echo; event "attack finished"; save_logs "$ATTACK_JOB" "$OUT/k6-attack.log"; ATTACK_RUNNING=0
  fi
  if job_done "$LEGIT_JOB"; then
    echo; event "legit traffic finished"; save_logs "$LEGIT_JOB" "$OUT/k6-legit.log"; break
  fi
  size=$(cx 'du -m /tmp/capture.pcap | cut -f1' 2>/dev/null || echo "?")
  printf '\r  %s  event-service pods=%s  attack=%s  capture=%s MB   ' "$(date +%H:%M:%S)" \
    "$(kubectl -n $NS get deploy $DEP -o jsonpath='{.status.replicas}')" \
    "$([ "$ATTACK_RUNNING" = 1 ] && echo on || echo off)" "$size"
  sleep 10
done
if [ "$ATTACK_RUNNING" = 1 ]; then
  for _ in $(seq 1 30); do job_done "$ATTACK_JOB" && break; sleep 10; done
  event "attack finished"; save_logs "$ATTACK_JOB" "$OUT/k6-attack.log"
fi
sleep 5
event "recording end"
T1=$(date +%s)

# --------------------------------------------------------------------------
# 5. Stop the capture and copy the file out
# --------------------------------------------------------------------------
log "Stop capture and copy it out"
cx 'kill -INT $(cat /tmp/tcpdump.pid); for i in 1 2 3 4 5 6 7 8 9 10; do kill -0 $(cat /tmp/tcpdump.pid) 2>/dev/null || break; sleep 1; done; cat /tmp/tcpdump.log' \
  > "$OUT/capture.log" 2>&1 || true
cat "$OUT/capture.log"
kubectl -n $NS cp --retries=5 -c "$CAP" "$NS/$POD:/tmp/capture.pcap" "$OUT/capture.pcap" >/dev/null
cx 'rm -f /tmp/capture.pcap; touch /tmp/stop' >/dev/null 2>&1 || true   # ends the capture container
MB=$(du -m "$OUT/capture.pcap" | cut -f1)
gzip -1 "$OUT/capture.pcap"
GZ_MB=$(du -m "$OUT/capture.pcap.gz" | cut -f1)

# proxy back to "count only" (the experiment runners set their own mode anyway)
[ "$BLOCK" = true ] && kubectl -n $NS set env deploy/$GW -c proxy BLOCK_ATTACK=false >/dev/null || true

# --------------------------------------------------------------------------
# 6. Labels + summary
# --------------------------------------------------------------------------
TA=$(awk -F, '/attack start/{print $1; exit}' "$EVENTS")
TB=$(awk -F, '/attack finished/{print $1; exit}' "$EVENTS")
cat > "$OUT/labels.env" <<LBL
# Ground truth for LUCID training/testing (by IP range). LUCID never sees this file.
SCENARIO=$SCEN
ATTACK_SHAPE=$SHAPE
PROXY_BLOCK=$BLOCK
ATTACK_CIDR=$ATTACK_CIDR
LEGIT_CIDR=$LEGIT_CIDR
APP_CIDR=$APP_CIDR
GATEWAY_IP=$GW_IP
SNAPLEN=$SNAPLEN
T_START=$T0
T_ATTACK_START=$TA
T_ATTACK_END=$TB
T_END=$T1
LBL

k6_totals() {
  grep -E "http_req_failed\.\.\." "$1" 2>/dev/null \
    | awk '{for(i=1;i<=NF;i++) if($i=="out"){f+=$(i-1); t+=$(i+2)}}
           END{ if (t>0) printf "%d requests, %d failed", t, f; else printf "?" }'
}
DROPPED=$(grep -o '[0-9]* packets dropped by kernel' "$OUT/capture.log" | awk '{print $1}')
CAPTURED=$(grep -o '[0-9]* packets captured' "$OUT/capture.log" | awk '{print $1}')
{
  echo "# LUCID recording: $SCEN"
  echo; echo '```'; cat "$OUT/config.txt"; echo '```'
  echo; echo "## Capture"; echo '```'
  echo "packets captured: ${CAPTURED:-?}   dropped by kernel: ${DROPPED:-?}   (should be 0)"
  echo "file: capture.pcap.gz  ${GZ_MB} MB  (uncompressed ${MB} MB)"
  echo "attacker range (label): $ATTACK_CIDR   legit range: $LEGIT_CIDR   gateway: $GW_IP"
  echo '```'
  echo; echo "## Traffic (k6 totals)"; echo '```'
  echo "legit:  $(k6_totals "$OUT/k6-legit.log")"
  echo "attack: $(k6_totals "$OUT/k6-attack.log")"
  echo '```'
  echo; echo "## Events"; echo '```'
  tail -n +2 "$EVENTS" | while IFS=, read -r ts ev; do printf '+%4ss  %s\n' "$(( ts - T0 ))" "$ev"; done
  echo '```'
} > "$OUT/summary.md"
rm -f "$OUT/.legit" "$OUT/.attack"

log "DONE."
cat "$OUT/summary.md"
echo
echo "Folder: $OUT"
