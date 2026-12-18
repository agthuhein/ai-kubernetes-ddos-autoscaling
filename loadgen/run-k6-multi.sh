set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

SCRIPT="${1:-}"; ROLE="${2:-}"; PODS="${3:-}"; shift 3 || true
[ -f "loadgen/k6/$SCRIPT" ] || { echo "script not found: loadgen/k6/$SCRIPT"; exit 1; }
case "$ROLE" in legit-load|attack-load) ;; *) echo "role must be legit-load or attack-load"; exit 1;; esac
case "$PODS" in ''|*[!0-9]*) echo "pods must be a number"; exit 1;; esac

NS=loadgen
K6_IMAGE="grafana/k6:1.7.1"
PROM_RW="http://kps-prometheus.monitoring.svc.cluster.local:9090/api/v1/write"
STAMP="$(date +%Y%m%d-%H%M%S)"
NAME="k6m-$(echo "$SCRIPT" | sed 's/\.js$//' | tr '._' '-')-$STAMP"

EARGS=""
for kv in "$@"; do EARGS="$EARGS -e $kv"; done

# A --tag on the k6 command line REPLACES the script's own options.tags
# (tested with k6 1.7.1). So we read traffic/profile from the script's
# "tags: { traffic: '...', profile: '...' }" line and pass them again,
# together with instance=<pod name>.
TRAFFIC=$(sed -nE "s/.*tags: *\{ *traffic: *'([^']+)'.*/\1/p" "loadgen/k6/$SCRIPT" | head -1)
PROFILE=$(sed -nE "s/.*tags: *\{.*profile: *'([^']+)'.*/\1/p" "loadgen/k6/$SCRIPT" | head -1)
[ -n "$TRAFFIC" ] && [ -n "$PROFILE" ] || { echo "no 'tags: { traffic: ..., profile: ... }' line in $SCRIPT"; exit 1; }
TAGS="--tag traffic=$TRAFFIC --tag profile=$PROFILE --tag instance=\$HOSTNAME"

kubectl get ns "$NS" >/dev/null 2>&1 || kubectl create ns "$NS" >/dev/null
kubectl -n "$NS" create configmap k6-scripts \
  --from-file=loadgen/k6/ --dry-run=client -o yaml | kubectl apply -f - >/dev/null
kubectl -n "$NS" create configmap k6-lib \
  --from-file=loadgen/k6/lib/ --dry-run=client -o yaml | kubectl apply -f - >/dev/null

echo "Launching $NAME on $ROLE: $PODS pods  (script=$SCRIPT env='$*' per pod)"

cat <<YAML | kubectl apply -f - >/dev/null
apiVersion: batch/v1
kind: Job
metadata:
  name: $NAME
  namespace: $NS
  labels: { app: k6, role: "$ROLE" }
spec:
  completionMode: Indexed
  completions: $PODS
  parallelism: $PODS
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
          command: ["sh", "-c"]
          args:
            - exec k6 run -o experimental-prometheus-rw $TAGS $EARGS /k6/$SCRIPT
          env:
            - { name: K6_PROMETHEUS_RW_SERVER_URL, value: "$PROM_RW" }
            - { name: K6_PROMETHEUS_RW_TREND_STATS, value: "p(50),p(90),p(95),p(99),avg,max" }
          resources:
            requests: { cpu: "25m",  memory: "64Mi" }
            limits:   { cpu: "500m", memory: "192Mi" }
          volumeMounts:
            - { name: scripts, mountPath: /k6 }
            - { name: lib,     mountPath: /k6/lib }
      volumes:
        - name: scripts
          configMap: { name: k6-scripts }
        - name: lib
          configMap: { name: k6-lib }
YAML

if [ -n "${K6_DETACH:-}" ]; then
  echo "$NAME" > "$K6_DETACH"
  exit 0
fi
echo "Job $NAME started ($PODS pods). Follow with: kubectl -n $NS get pods -l job-name=$NAME"
