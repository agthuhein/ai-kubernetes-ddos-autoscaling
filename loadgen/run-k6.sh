set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

SCRIPT="${1:-}"; ROLE="${2:-}"; shift 2 || true
[ -f "loadgen/k6/$SCRIPT" ] || { echo "script not found: loadgen/k6/$SCRIPT"; exit 1; }
case "$ROLE" in legit-load|attack-load) ;; *) echo "role must be legit-load or attack-load"; exit 1;; esac

NS=loadgen
K6_IMAGE="grafana/k6:1.7.1"
PROM_RW="http://kps-prometheus.monitoring.svc.cluster.local:9090/api/v1/write"
STAMP="$(date +%Y%m%d-%H%M%S)"
NAME="k6-$(echo "$SCRIPT" | sed 's/\.js$//' | tr '._' '-')-$STAMP"

# Build k6 -e flags from the remaining KEY=VALUE args, as JSON fragments that
# are spliced into the Job container's args below (this is what makes
# ARGS="RATE=400 DURATION=5m" actually reach the script).
EARGS=""
for kv in "$@"; do EARGS="$EARGS, \"-e\", \"$kv\""; done
# Pretty-print the env for the run log
ENV_DESC="$*"

kubectl get ns "$NS" >/dev/null 2>&1 || kubectl create ns "$NS" >/dev/null

# Scripts live in two ConfigMaps so the ./lib/common.js import resolves:
#   /k6            <- top-level scripts
#   /k6/lib        <- shared library
# (--from-file on a directory does not recurse, so lib/ is excluded here.)
kubectl -n "$NS" create configmap k6-scripts \
  --from-file=loadgen/k6/ --dry-run=client -o yaml \
  | kubectl apply -f - >/dev/null
kubectl -n "$NS" create configmap k6-lib \
  --from-file=loadgen/k6/lib/ --dry-run=client -o yaml \
  | kubectl apply -f - >/dev/null

echo "Launching $NAME on $ROLE  (script=$SCRIPT env='${ENV_DESC}')"

cat <<YAML | kubectl apply -f - >/dev/null
apiVersion: batch/v1
kind: Job
metadata:
  name: $NAME
  namespace: $NS
  labels: { app: k6, role: "$ROLE" }
spec:
  backoffLimit: 0
  ttlSecondsAfterFinished: 3600
  template:
    metadata:
      labels: { app: k6, role: "$ROLE" }
    spec:
      restartPolicy: Never
      nodeSelector:
        testbed/role: $ROLE
      containers:
        - name: k6
          image: $K6_IMAGE
          args: ["run", "-o", "experimental-prometheus-rw"$EARGS, "/k6/$SCRIPT"]
          env:
            - { name: K6_PROMETHEUS_RW_SERVER_URL, value: "$PROM_RW" }
            - { name: K6_PROMETHEUS_RW_TREND_STATS, value: "p(50),p(90),p(95),p(99),avg,max" }
          resources:
            requests: { cpu: "500m", memory: "256Mi" }
            limits:   { cpu: "2",    memory: "1Gi" }
          volumeMounts:
            - { name: scripts, mountPath: /k6 }
            - { name: lib,     mountPath: /k6/lib }
      volumes:
        - name: scripts
          configMap: { name: k6-scripts }
        - name: lib
          configMap: { name: k6-lib }
YAML

# Detached mode (used by experiments/run-experiment.sh): write the Job name to
# the file given in K6_DETACH and return immediately instead of following logs.
if [ -n "${K6_DETACH:-}" ]; then
  echo "$NAME" > "$K6_DETACH"
  exit 0
fi

echo "Waiting for the pod to start..."
kubectl -n "$NS" wait --for=condition=ready pod -l job-name="$NAME" --timeout=120s >/dev/null 2>&1 || true
echo "----- k6 output (Ctrl-C stops watching; the Job keeps running) -----"
kubectl -n "$NS" logs -f "job/$NAME" || true
echo "-------------------------------------------------------------------"
echo "Job $NAME finished. Metrics are in Prometheus (labels traffic/profile)."
echo "Delete it with: kubectl -n $NS delete job $NAME"
