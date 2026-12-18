#!/usr/bin/env bash
# SeatSurge Exp 4, 5, 6 - LUCID (AI detector) in front of the HPA, LIVE.
# (Exp 1: ss-run-experiment.sh, Exp 2: ss-run-attack-experiment.sh,
#  Exp 3: ss-run-ratelimit-experiment.sh.)
#
#   experiments/ss-run-lucid-experiment.sh exp4a  (make exp4a)  PUBLIC model,  concentrated flood, 1 IP   (= Exp 3a traffic)
#   experiments/ss-run-lucid-experiment.sh exp4b  (make exp4b)  PUBLIC model,  distributed flood, 32 IPs (= Exp 3b traffic)
#   experiments/ss-run-lucid-experiment.sh exp5a  (make exp5a)  ADAPTED model, concentrated flood, 1 IP
#   experiments/ss-run-lucid-experiment.sh exp5b  (make exp5b)  ADAPTED model, distributed flood, 32 IPs
#   experiments/ss-run-lucid-experiment.sh exp6   (make exp6)   ADAPTED model, NO attack: legitimate surge
#        (Exp 1 profile, 100 -> 600 req/s in 120 s, hold 180 s, down in 60 s) from LEGIT_PODS IPs
#        - does LUCID block real users?
# The flood is keep-alive HTTP (ss-attack-flood.js), as in Exp 2 and 3.
#
# The defence: the LUCID detector runs as a sidecar in the gateway pod
# (Exp 4: lucid-detector:v1, public model 10t-10n-public-v1; Exp 5/6:
# lucid-detector:v2, adapted model 10t-10n-adapted-v1). Every
# 10 s it scores each connection; an IP whose connections are mostly flagged goes
# on its attack-IP list for BLOCK_TTL s. The proxy (DETECTOR=lucid) asks for the
# list every second and blocks those IPs (403). LUCID never sees the attacker IP
# range; the proxy uses it only as the truth, to count LUCID's mistakes.
# The HPA scales on what LUCID calls legit (seatsurge_legit_requests_per_second,
# i.e. on what is not blocked.
#
# Same timeline and same total traffic as Exp 2 and 3:
#   legit : LEGIT_PODS pods (IPs), together T/2 = 100 req/s, 12 min
#   attack: starts at 60 s, 0 -> ATTACK_X*T = 800 req/s over 3 min, holds 2 min
#
# The sidecar is added to the running gateway with kubectl patch (30-gateway.yaml
# is not changed) and removed again at the end, together with DETECTOR=oracle.
#
# Env: EVENT_TARGET=200  ATTACK_X=4  LEGIT_PODS=5  ATTACK_PODS=32  COOLDOWN=480
#      THRESHOLD=0.5  IP_RULE=majority  CONSECUTIVE=1  BLOCK_TTL=30   (LUCID sidecar)
#      ACTION=block (default, 403) | limit: IPs on LUCID's list are limited to LIMIT_RPS req/s (429)
#             instead of blocked = LUCID + rate limiting (results: ...-limit<N>)
#      LIMIT_RPS=10  (ACTION=limit)
#      RECHECK=true  "block, then check again": blocked traffic does not renew a block; after
#                    BLOCK_TTL the IP is judged again on fresh traffic (results: ...-recheck)
# The model follows from the experiment: Exp 4 = public, Exp 5 and 6 = adapted.
#      LUCID_MODEL=clean (Exp 5, 6 only): the CLEAN adapted model (lucid-detector:v3, model
#                  10t-10n-clean-v1, trained on bias-audited lab data; results: ...-clean)
# Needs: make lucid-detector-image (Exp 4)  /  make lucid-adapted-image (Exp 5, 6)
#        /  make lucid-clean-image (LUCID_MODEL=clean)
# LAB USE ONLY: all traffic stays inside the local kind cluster.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
EXP="${1:-}"
T="${EVENT_TARGET:-200}"
ATTACK_X="${ATTACK_X:-4}"
LEGIT_PODS="${LEGIT_PODS:-5}"
ATTACK_PODS="${ATTACK_PODS:-32}"
COOLDOWN="${COOLDOWN:-480}"
THRESHOLD="${THRESHOLD:-0.5}"
IP_RULE="${IP_RULE:-majority}"
CONSECUTIVE="${CONSECUTIVE:-1}"
BLOCK_TTL="${BLOCK_TTL:-30}"
RECHECK="${RECHECK:-false}"
ACTION="${ACTION:-block}"
LIMIT_RPS="${LIMIT_RPS:-10}"
case "$ACTION" in block|limit) ;; *) echo "ACTION must be block or limit" >&2; exit 1 ;; esac
NS=seatsurge
DEP=event-service
GW=gateway
case "$EXP" in
  exp4a|exp4b)       MODEL=public;  IMG=lucid-detector:v1; MODEL_RUN=10t-10n-public-v1 ;;
  exp5a|exp5b|exp6)  MODEL=adapted; IMG=lucid-detector:v2; MODEL_RUN=10t-10n-adapted-v1 ;;
  *) echo "usage: $0 exp4a|exp4b|exp5a|exp5b|exp6" >&2; exit 1 ;;
esac
SUFFIX=""
LUCID_MODEL="${LUCID_MODEL:-adapted}"
case "$LUCID_MODEL" in
  adapted) ;;
  clean)
    [ "$MODEL" = adapted ] || { echo "LUCID_MODEL=clean is for Exp 5 and 6 only" >&2; exit 1; }
    MODEL=clean; IMG=lucid-detector:v3; MODEL_RUN=10t-10n-clean-v1; SUFFIX="-clean" ;;
  cloud)   # same method as adapted, but trained on GKE recordings (lucid-detector:v4; results: ...-cloudmodel)
    [ "$MODEL" = adapted ] || { echo "LUCID_MODEL=cloud is for Exp 5 and 6 only" >&2; exit 1; }
    MODEL=cloud; IMG=lucid-detector:v4; MODEL_RUN=10t-10n-cloud-v1; SUFFIX="-cloudmodel" ;;
  *) echo "LUCID_MODEL must be adapted, clean or cloud" >&2; exit 1 ;;
esac
[ "$RECHECK" = true ] && SUFFIX="${SUFFIX}-recheck"
[ "$ACTION" = limit ] && SUFFIX="${SUFFIX}-limit${LIMIT_RPS}"
if [ "$ACTION" = limit ]; then ACTION_DESC="limit to $LIMIT_RPS req/s per listed IP (429)"; else ACTION_DESC="block (403)"; fi

log() { printf '\n\033[1;34m[%s] %s\033[0m\n' "$(date +%H:%M:%S)" "$*"; }
die() { printf '\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }

LEGIT_TOTAL=$(( T / 2 ))
LEGIT_PER_POD=$(( LEGIT_TOTAL / LEGIT_PODS ))
ATTACK_TOTAL=$(( T * ATTACK_X ))
case "$EXP" in
  exp4a|exp5a) SHAPE=concentrated; ATTACK_SCRIPT=ss-attack-flood.js; STYLE="keep-alive" ;;
  exp4b|exp5b) SHAPE=distributed;  ATTACK_SCRIPT=ss-attack-flood.js; STYLE="keep-alive" ;;
  exp6)        SHAPE=none;         ATTACK_SCRIPT=none;               STYLE="no attack" ;;
esac
if [ "$SHAPE" = concentrated ]; then
  ATTACK_PER_POD=$ATTACK_TOTAL; ATTACK_DESC="1 pod x $ATTACK_TOTAL req/s"
else
  ATTACK_PER_POD=$(( ATTACK_TOTAL / ATTACK_PODS )); ATTACK_DESC="$ATTACK_PODS pods x $ATTACK_PER_POD req/s"
fi
# (no "[ ] && echo" inside an assignment: with set -e its non-zero status would stop the script)
MODEL_DESC="$MODEL model"
if [ "$RECHECK" = true ]; then MODEL_DESC="$MODEL_DESC, re-check after ${BLOCK_TTL}s block"; fi
if [ "$ACTION" = limit ]; then MODEL_DESC="$MODEL_DESC, limit ${LIMIT_RPS} req/s instead of block"; fi
TITLE="Exp ${EXP#exp} - LUCID ($MODEL_DESC), $SHAPE flood ($STYLE)"
LEGIT_ARGS="RATE=$LEGIT_PER_POD HOLD=720 MAXVU=200"
if [ "$SHAPE" = none ]; then
  # legitimate surge, same total profile as Exp 1: 100 -> 600 req/s (T/2 -> 3T), now from LEGIT_PODS IPs
  SURGE_BASE=$(( T / 2 / LEGIT_PODS )); SURGE_PEAK=$(( T * 3 / LEGIT_PODS ))
  TITLE="Exp 6 - LUCID ($MODEL_DESC), legitimate traffic surge, NO attack"
  LEGIT_ARGS="BASE=$SURGE_BASE RATE=$SURGE_PEAK RAMP_UP=120 HOLD=180 RAMP_DOWN=60 MAXVU=200"
  LEGIT_DESC="surge $(( SURGE_BASE * LEGIT_PODS )) -> $(( SURGE_PEAK * LEGIT_PODS )) req/s"
else
  LEGIT_DESC="$LEGIT_TOTAL req/s"
fi
ATTACK_ARGS="RATE=$ATTACK_PER_POD RAMP=180 DURATION=300"
ATTACK_DELAY=60

OUT="experiments/results/ss-${EXP}${SUFFIX}${RESULT_SUFFIX:-}-$(date +%Y%m%d-%H%M%S)"   # RESULT_SUFFIX=-gke in the cloud
mkdir -p "$OUT"
EVENTS="$OUT/events.csv"; echo "epoch,event" > "$EVENTS"
event() { echo "$(date +%s),$1" >> "$EVENTS"; log "$1"; }

cidr() { kubectl get nodes -l "testbed/role=$1" -o jsonpath='{.items[0].spec.podCIDR}'; }
kubectl get nodes >/dev/null 2>&1 || die "cluster not reachable. Run: make up"
kubectl -n $NS get deploy $DEP $GW >/dev/null 2>&1 || die "SeatSurge not deployed. Run: make up"
ATTACK_CIDR=$(cidr attack-load); LEGIT_CIDR=$(cidr legit-load)
[ -n "$ATTACK_CIDR" ] && [ -n "$LEGIT_CIDR" ] || die "no podCIDR on the attack-load / legit-load nodes"

cat > "$OUT/config.txt" <<CFG
experiment: SeatSurge $TITLE
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: $T req/s per pod
detector: LUCID sidecar $IMG (model $MODEL_RUN), action $ACTION_DESC
lucid: THRESHOLD=$THRESHOLD IP_RULE=$IP_RULE CONSECUTIVE=$CONSECUTIVE BLOCK_TTL=$BLOCK_TTL RECHECK=$RECHECK TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range $ATTACK_CIDR   legit range $LEGIT_CIDR
legit:  ss-users.js $LEGIT_PODS pods x ($LEGIT_ARGS) = $LEGIT_DESC
attack: $([ "$SHAPE" = none ] && echo "none" || echo "$ATTACK_SCRIPT $ATTACK_DESC = $ATTACK_TOTAL req/s ($ATTACK_ARGS, starts ${ATTACK_DELAY}s after legit)")
started: $(date)
CFG
log "$TITLE  ->  results in $OUT"

# --------------------------------------------------------------------------
# 1. Preflight + reset + LUCID sidecar
# --------------------------------------------------------------------------
APP_NODE=$(kubectl get nodes -l testbed/role=app -o jsonpath='{.items[0].metadata.name}')
# kind: the image must be loaded into the node. GKE (IMAGE_PREFIX set): pulled from Artifact Registry.
[ -n "${IMAGE_PREFIX:-}" ] || docker exec "$APP_NODE" crictl images 2>/dev/null | grep 'lucid-detector' | grep -q "${IMG#*:}" \
  || die "LUCID detector image $IMG not in the cluster. Run: make lucid-detector-image (Exp 4), make lucid-adapted-image (Exp 5, 6) or make lucid-clean-image (LUCID_MODEL=clean)"
for i in $(seq 1 36); do
  kubectl get --raw "/apis/external.metrics.k8s.io/v1beta1" 2>/dev/null \
    | grep -q seatsurge_legit_requests_per_second && break
  [ "$i" = 1 ] && log "Waiting for the adapter to publish seatsurge_legit_requests_per_second (up to 3 min)"
  [ "$i" = 36 ] && die "adapter has no 'legit' metric. Run: make adapter-reload"
  sleep 5
done

restore() {   # back to the normal gateway (no sidecar, oracle detector) - also on Ctrl-C / error
  kubectl -n $NS patch deploy $GW --type=strategic \
    -p '{"spec":{"template":{"spec":{"containers":[{"name":"lucid","$patch":"delete"}]}}}}' >/dev/null 2>&1 || true
  kubectl -n $NS set env deploy/$GW -c proxy DETECTOR=oracle BLOCK_ATTACK=false >/dev/null 2>&1 || true
}

log "Reset: stop load, remove HPA, event-service -> 1 pod; gateway + LUCID sidecar, proxy DETECTOR=lucid (block)"
kubectl -n loadgen delete jobs -l app=k6 --ignore-not-found >/dev/null 2>&1 || true
kubectl -n $NS delete hpa $DEP --ignore-not-found >/dev/null
kubectl -n $NS patch deploy $GW --type=strategic -p "$(cat <<JSON
{"spec":{"template":{"spec":{"containers":[{
  "name":"lucid","image":"${IMAGE_PREFIX:-}$IMG","imagePullPolicy":"IfNotPresent",
  "env":[{"name":"POD_IP","valueFrom":{"fieldRef":{"fieldPath":"status.podIP"}}},
         {"name":"THRESHOLD","value":"$THRESHOLD"},{"name":"IP_RULE","value":"$IP_RULE"},
         {"name":"CONSECUTIVE","value":"$CONSECUTIVE"},{"name":"BLOCK_TTL","value":"$BLOCK_TTL"},
         {"name":"RECHECK","value":"$RECHECK"}],
  "ports":[{"name":"lucid-api","containerPort":9100}],
  "securityContext":{"capabilities":{"add":["NET_RAW","NET_ADMIN"]}},
  "resources":{"requests":{"cpu":"500m","memory":"256Mi"},"limits":{"cpu":"4","memory":"1Gi"}},
  "readinessProbe":{"httpGet":{"path":"/healthz","port":9100},"periodSeconds":5}}]}}}}
JSON
)" >/dev/null
kubectl -n $NS set env deploy/$GW -c proxy DETECTOR=lucid BLOCK_ATTACK=true ATTACK_CIDR="$ATTACK_CIDR" \
  NOISE_FP=0 NOISE_FN=0 RATE_LIMIT_RPS=0 LUCID_ACTION="$ACTION" LUCID_LIMIT_RPS="$LIMIT_RPS" >/dev/null
trap restore EXIT
kubectl -n $NS rollout status deploy/$GW --timeout=5m >/dev/null
sleep 10   # Nginx needs a few seconds to look up the pod addresses after a restart
GW_POD=""   # the new gateway pod: has the lucid container and is not being deleted
for _ in $(seq 1 30); do
  GW_POD=$(kubectl -n $NS get pods -l app=$GW -o jsonpath='{range .items[*]}{.metadata.name} {.metadata.deletionTimestamp} {.spec.containers[*].name}{"\n"}{end}' \
    | awk 'NF>=2 && $0 ~ / lucid/ && $2 !~ /T/ {print $1; exit}')
  [ -n "$GW_POD" ] && break
  sleep 2
done
[ -n "$GW_POD" ] || die "no gateway pod with the LUCID sidecar"
for _ in $(seq 1 30); do
  kubectl -n $NS exec "$GW_POD" -c lucid -- true >/dev/null 2>&1 && break
  sleep 2
done
kubectl -n $NS exec "$GW_POD" -c lucid -- python3 -c \
  "import urllib.request;print(urllib.request.urlopen('http://127.0.0.1:9100/healthz').read().decode().strip())" \
  >/dev/null 2>&1 || die "LUCID sidecar not answering in $GW_POD (kubectl -n $NS logs $GW_POD -c lucid)"
echo "gateway pod $GW_POD: proxy + nginx + lucid sidecar running"
kubectl -n $NS scale deploy/$DEP --replicas=1 >/dev/null
kubectl -n $NS rollout status deploy/$DEP --timeout=5m >/dev/null
for _ in $(seq 1 60); do
  r=$(kubectl -n $NS get deploy $DEP -o jsonpath='{.status.replicas}')
  ready=$(kubectl -n $NS get deploy $DEP -o jsonpath='{.status.readyReplicas}')
  [ "$r" = "1" ] && [ "$ready" = "1" ] && break
  sleep 5
done

# --------------------------------------------------------------------------
# 2. Warm-up + HPA
# --------------------------------------------------------------------------
log "Warm-up (60 s light traffic from $LEGIT_PODS IPs) and attach HPA (legit, target $T req/s per pod)"
K6_DETACH="$OUT/.warmup" ./loadgen/run-k6-multi.sh ss-users.js legit-load "$LEGIT_PODS" \
  "RATE=$LEGIT_PER_POD" HOLD=60 MAXVU=200 >/dev/null
sed "s/__TARGET__/$T/" k8s/autoscaling/seatsurge/hpa-event-legit.yaml | kubectl apply -f - >/dev/null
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
job_done() {
  local c
  c=$(kubectl -n loadgen get job "$1" -o jsonpath='{range .status.conditions[*]}{.type}={.status} {end}' 2>/dev/null || true)
  case "$c" in *Complete=True*|*Failed=True*) return 0 ;; *) return 1 ;; esac
}
wj=$(cat "$OUT/.warmup")
for _ in $(seq 1 36); do job_done "$wj" && break; sleep 5; done
sleep 20

# --------------------------------------------------------------------------
# 3. Recorder (every 5 s): replicas, ready, HPA metric, IPs on LUCID's list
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
trap 'kill $REC_PID 2>/dev/null || true; restore' EXIT

# --------------------------------------------------------------------------
# 4. Traffic
# --------------------------------------------------------------------------
T0=$(date +%s)
if [ "$SHAPE" = none ]; then
  event "legit surge start ($LEGIT_PODS IPs - $LEGIT_DESC)"   # no comma: events.csv is comma-separated
else
  event "legit traffic start ($LEGIT_PODS IPs x $LEGIT_PER_POD req/s)"
fi
# shellcheck disable=SC2086
K6_DETACH="$OUT/.legit" ./loadgen/run-k6-multi.sh ss-users.js legit-load "$LEGIT_PODS" $LEGIT_ARGS >/dev/null
if [ "$SHAPE" != none ]; then
  sleep "$ATTACK_DELAY"
  event "attack start ($ATTACK_DESC - $STYLE)"
fi
if [ "$SHAPE" = none ]; then
  : > "$OUT/.attack"
elif [ "$SHAPE" = concentrated ]; then
  # shellcheck disable=SC2086
  K6_DETACH="$OUT/.attack" ./loadgen/run-k6.sh "$ATTACK_SCRIPT" attack-load $ATTACK_ARGS >/dev/null
else
  # shellcheck disable=SC2086
  K6_DETACH="$OUT/.attack" ./loadgen/run-k6-multi.sh "$ATTACK_SCRIPT" attack-load "$ATTACK_PODS" \
    $ATTACK_ARGS MAXVU=50 >/dev/null
fi
LEGIT_JOB=$(cat "$OUT/.legit"); ATTACK_JOB=$(cat "$OUT/.attack")

save_logs() { kubectl -n loadgen logs -l job-name="$1" --tail=-1 --prefix --max-log-requests=64 > "$2" 2>&1 || true; }
on_list() { kubectl -n $NS exec "$GW_POD" -c lucid -- python3 -c \
  "import urllib.request;print(len(urllib.request.urlopen('http://127.0.0.1:9100/attack-ips').read().split()))" 2>/dev/null || echo "?"; }

log "Running... watch live in another terminal with:  make watch"
ATTACK_RUNNING=1; [ "$SHAPE" = none ] && ATTACK_RUNNING=0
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
  printf '\r  %s  event-service pods=%s  metric=%s  attack=%s  LUCID list=%s IPs   ' "$(date +%H:%M:%S)" \
    "$(kubectl -n $NS get deploy $DEP -o jsonpath='{.status.replicas}')" "$(hpa_value)" \
    "$([ "$ATTACK_RUNNING" = 1 ] && echo on || echo off)" "$(on_list)"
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
TB=$(awk -F, '/attack finished/{print $1; exit}' "$EVENTS")
if [ "$SHAPE" = none ]; then   # no attack: the "window" is the surge (legit start .. legit end)
  TA=$T0; TB=$(awk -F, '/legit traffic finished/{print $1; exit}' "$EVENTS"); WIN_NAME="surge"
else
  WIN_NAME="attack"
fi
TA=${TA:-$T0}; TB=${TB:-$T1}
kubectl -n $NS logs "$GW_POD" -c lucid --tail=-1 > "$OUT/lucid.log" 2>&1 || true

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
PX="namespace=\"$NS\""
prom traffic_by_verdict  "sum(rate(proxy_requests_total{$PX,backend=\"event\"}[30s])) by (verdict)"
prom detector_by_truth   "sum(rate(proxy_detector_requests_total{$PX,backend=\"event\"}[30s])) by (verdict, truth)"
prom traffic_by_backend  "sum(rate(proxy_requests_total{$PX}[30s])) by (backend, verdict)"
prom lucid_attack_ips    "max(proxy_lucid_attack_ips{$PX})"
prom replicas            "kube_deployment_status_replicas{$PX,deployment=\"$DEP\"}"
prom cpu_by_pod          "sum(rate(container_cpu_usage_seconds_total{$PX,container!=\"\",container!=\"POD\"}[1m])) by (pod)"
prom cpu_gateway         "sum(rate(container_cpu_usage_seconds_total{$PX,pod=~\"gateway-.*\",container!=\"\",container!=\"POD\"}[1m])) by (container)"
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
# LUCID's decisions as applied by the proxy (all backends, whole run): verdict = LUCID, truth = IP range
D="proxy_detector_requests_total{$PX"
LEGIT_SEEN=$(q "sum(increase($D,truth=\"legit\"}[${RUN}s]))" "$T1")
LEGIT_BLOCKED=$(q "sum(increase($D,truth=\"legit\",verdict=\"attack\"}[${RUN}s]))" "$T1")
ATT_SEEN=$(q "sum(increase($D,truth=\"attack\"}[${RUN}s]))" "$T1")
ATT_BLOCKED=$(q "sum(increase($D,truth=\"attack\",verdict=\"attack\"}[${RUN}s]))" "$T1")
POLL_ERR=$(q "max(proxy_lucid_poll_errors_total{$PX})" "$T1")
# ACTION=limit: requests answered 429 because the IP was on LUCID's list (listed IPs still get LIMIT_RPS req/s)
LIM_LEGIT=$(q "sum(increase(proxy_lucid_limited_total{$PX,truth=\"legit\"}[${RUN}s]))" "$T1")
LIM_ATT=$(q "sum(increase(proxy_lucid_limited_total{$PX,truth=\"attack\"}[${RUN}s]))" "$T1")
ATT_REQ=$(q "sum(increase(k6_http_reqs_total{traffic=\"attack\"}[${RUN}s]))" "$T1")
ATT_OK=$(q "sum(increase(k6_http_reqs_total{traffic=\"attack\",status=\"200\"}[${RUN}s]))" "$T1")
pct() { python3 -c "import sys; a,b=sys.argv[1:]; print(f'{100*float(a)/float(b):.1f} %' if float(b) else '?')" "${1:-0}" "${2:-0}" 2>/dev/null || echo "?"; }

# --------------------------------------------------------------------------
# 7. Summary
# --------------------------------------------------------------------------
STATS=$(awk -F, -v t0="$T0" -v ta="$TA" 'NR>1 && $2!="" {
    s+=$2; if ($2>max) {max=$2; tmax=$1-t0; tmaxa=$1-ta}; extra+=($2-1) }
  END { printf "max_replicas=%d\n", max
        if (max <= 1) { print "time_to_max_s=n/a   (never scaled)" }
        else printf "time_to_max_s=%d   (from legit start)\ntime_to_max_after_attack_s=%d\n", tmax, tmaxa
        printf "pod_minutes=%.1f\nextra_pod_minutes=%.1f   (pods above 1)\n", s*5/60, extra*5/60 }' "$REC")
k6_totals() {
  grep -E "http_req_failed\.\.\." "$1" 2>/dev/null \
    | awk '{for(i=1;i<=NF;i++) if($i=="out"){f+=$(i-1); t+=$(i+2)}}
           END{ if (t>0) printf "%d requests, %d failed (%.2f%%)", t, f, 100*f/t; else printf "?" }'
}
per_pod() {
  grep -E "$2" "$1" 2>/dev/null | sed -E 's/^\[pod\/([^/]+)\/k6\] */\1  /; s/ +/ /g' | sed 's/^/  /' || true
}

{
  echo "# SeatSurge $TITLE"
  echo; echo '```'; cat "$OUT/config.txt"; echo '```'
  echo; echo "## Scaling (event-service)"; echo '```'; echo "$STATS"; echo '```'
  echo; echo "## Events"; echo '```'; awk -F, -v t0="$T0" 'NR>1{printf "+%4ds  %s\n", $1-t0, $2}' "$EVENTS"; echo '```'
  echo; echo "## Legit users DURING the $WIN_NAME (${WIN} s window)"; echo '```'
  echo "requests=${LEGIT_REQ_ATT:-?}   failed=${LEGIT_FAIL_ATT:-?}"
  echo "worst P95=${LEGIT_P95_ATT:-?} ms   worst P99=${LEGIT_P99_ATT:-?} ms   (worst moment during the $WIN_NAME, worst of all legit IPs)"
  echo '```'
  echo; echo "## LUCID decisions applied by the proxy (whole run, all backends)"; echo '```'
  if [ "$ACTION" = limit ]; then
    echo "attack requests from listed IPs:          ${ATT_BLOCKED:-?} of ${ATT_SEEN:-?}  ($(pct "$ATT_BLOCKED" "$ATT_SEEN"))"
    echo "  of these limited (429):                 ${LIM_ATT:-?}  ($(pct "$LIM_ATT" "$ATT_SEEN") of all attack requests stopped)"
    echo "legit requests from listed IPs (mistakes): ${LEGIT_BLOCKED:-?} of ${LEGIT_SEEN:-?}  ($(pct "$LEGIT_BLOCKED" "$LEGIT_SEEN"))"
    echo "  of these limited (429):                 ${LIM_LEGIT:-?}  ($(pct "$LIM_LEGIT" "$LEGIT_SEEN") of all legit requests stopped)"
  else
    echo "attack requests blocked (403):           ${ATT_BLOCKED:-?} of ${ATT_SEEN:-?}  ($(pct "$ATT_BLOCKED" "$ATT_SEEN"))"
    echo "legit requests blocked (403, mistakes):  ${LEGIT_BLOCKED:-?} of ${LEGIT_SEEN:-?}  ($(pct "$LEGIT_BLOCKED" "$LEGIT_SEEN"))"
  fi
  echo "proxy could not reach the sidecar (polls): ${POLL_ERR:-?}"
  echo "k6 cross-check (attacker side): sent ${ATT_REQ:-?}, answered 200: ${ATT_OK:-?}"
  echo '```'
  echo; echo "## LUCID sidecar (its own log, per 10 s window)"; echo '```'
  python3 experiments/ss-lucid-live-summary.py "$OUT/lucid.log" "$ATTACK_CIDR" "$LEGIT_CIDR" "$TA" "$TB" 2>&1 || true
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
  if [ "$SHAPE" = none ]; then
    echo "no attack in this run (legitimate surge only)"
  elif [ "$SHAPE" = concentrated ]; then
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
log "Restoring the normal gateway (no LUCID sidecar, DETECTOR=oracle)"
trap - EXIT
restore
kubectl -n $NS rollout status deploy/$GW --timeout=5m >/dev/null || true
log "DONE. Results:"
cat "$OUT/summary.md"
echo; echo "Folder: $OUT    (next: make diagnose)"
