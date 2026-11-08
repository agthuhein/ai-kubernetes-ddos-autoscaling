#!/usr/bin/env bash
# Step 1: create the thesis testbed on kind.
#   1. kind cluster (1 control-plane + 4 role workers)
#   2. metrics-server (needed by the CPU-based HPA)
#   3. kube-prometheus-stack (Prometheus + Grafana) on the monitoring node
#   4. Bookinfo on the app node
#   5. record pod IP ranges and tool versions, then run verify.sh
# Safe to re-run: existing pieces are upgraded in place.
set -euo pipefail

CLUSTER=ai-ddos-lab
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

log() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
die() { printf '\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }

# --- 0. prerequisites -------------------------------------------------------
log "Checking prerequisites"
for tool in docker kind kubectl helm; do
  command -v "$tool" >/dev/null 2>&1 || die "'$tool' not found. Install it first (see README.md)."
done
docker info >/dev/null 2>&1 || die "Docker is not running. Start Docker Desktop."

CPUS=$(docker info --format '{{.NCPU}}')
MEM_GB=$(( $(docker info --format '{{.MemTotal}}') / 1024 / 1024 / 1024 ))
echo "Docker resources: ${CPUS} CPUs, ${MEM_GB} GB memory"
if [ "$CPUS" -lt 6 ] || [ "$MEM_GB" -lt 9 ]; then
  echo "WARNING: recommended is >= 6 CPUs and >= 10 GB (Docker Desktop > Settings > Resources)."
fi

# --- 1. kind cluster --------------------------------------------------------
if kind get clusters 2>/dev/null | grep -qx "$CLUSTER"; then
  log "kind cluster '$CLUSTER' already exists, reusing it"
else
  log "Creating kind cluster '$CLUSTER'"
  kind create cluster --config cluster/kind-cluster.yaml --wait 180s
fi
kubectl config use-context "kind-$CLUSTER" >/dev/null

# Make sure role labels are set (also covers kind versions that ignore 'labels').
kubectl label node "$CLUSTER-worker"  testbed/role=app         --overwrite >/dev/null
kubectl label node "$CLUSTER-worker2" testbed/role=legit-load  --overwrite >/dev/null
kubectl label node "$CLUSTER-worker3" testbed/role=attack-load --overwrite >/dev/null
kubectl label node "$CLUSTER-worker4" testbed/role=monitoring  --overwrite >/dev/null
kubectl wait --for=condition=Ready nodes --all --timeout=180s
kubectl get nodes -L testbed/role

# --- 2. Helm charts (pinned versions, downloaded once, cached) --------------
# All chart versions are pinned -> every run installs the same stack.
# Charts are cached in cluster/.cache/ (git-ignored), so later runs do not
# need the internet for them. Download order: OCI registry (ghcr.io) first,
# because GitHub's release downloads often time out (504); Helm repo second.
METRICS_SERVER_VERSION="3.14.0"
KPS_VERSION="92.3.0"            # operator v0.94.1 (93.x/v0.95.1 has no ARM64 image)
ADAPTER_VERSION="5.3.0"

CHART_CACHE="$ROOT/cluster/.cache"
mkdir -p "$CHART_CACHE"

log "Preparing Helm charts (cache: cluster/.cache)"
helm repo add metrics-server https://kubernetes-sigs.github.io/metrics-server/ >/dev/null 2>&1 || true
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts >/dev/null 2>&1 || true
helm repo update >/dev/null 2>&1 || echo "  (helm repo update failed - continuing, cached/OCI charts are used)"

# fetch_chart <name> <version> <helm-repo/chart> [oci://reference]
# Prints the path of a valid local .tgz, or stops the script.
fetch_chart() {
  local name=$1 version=$2 repo_chart=$3 oci_ref=${4:-}
  local file="$CHART_CACHE/$name-$version.tgz"

  # remove a broken file (e.g. an HTML error page from a failed download)
  if [ -f "$file" ] && ! tar -tzf "$file" >/dev/null 2>&1; then
    rm -f "$file"
  fi

  local attempt
  for attempt in 1 2 3; do
    [ -f "$file" ] && break
    if [ -n "$oci_ref" ]; then
      helm pull "$oci_ref" --version "$version" -d "$CHART_CACHE" >/dev/null 2>&1 && continue
    fi
    helm pull "$repo_chart" --version "$version" -d "$CHART_CACHE" >/dev/null 2>&1 && continue
    echo "  $name $version: download failed (attempt $attempt/3), retrying in 15 s..." >&2
    sleep 15
  done

  tar -tzf "$file" >/dev/null 2>&1 || die "could not download chart $name $version"
  echo "$file"
}

METRICS_SERVER_CHART=$(fetch_chart metrics-server "$METRICS_SERVER_VERSION" metrics-server/metrics-server)
KPS_CHART=$(fetch_chart kube-prometheus-stack "$KPS_VERSION" prometheus-community/kube-prometheus-stack             oci://ghcr.io/prometheus-community/charts/kube-prometheus-stack)
ADAPTER_CHART=$(fetch_chart prometheus-adapter "$ADAPTER_VERSION" prometheus-community/prometheus-adapter             oci://ghcr.io/prometheus-community/charts/prometheus-adapter)
echo "  charts ready: metrics-server $METRICS_SERVER_VERSION, kube-prometheus-stack $KPS_VERSION, prometheus-adapter $ADAPTER_VERSION"

# --- 3. metrics-server ------------------------------------------------------
log "Installing metrics-server"
helm upgrade --install metrics-server "$METRICS_SERVER_CHART" \
  --namespace kube-system \
  --set 'args={--kubelet-insecure-tls}' \
  --set nodeSelector.testbed/role=monitoring \
  --wait --timeout 5m

# --- 4. monitoring ----------------------------------------------------------
log "Installing kube-prometheus-stack (Prometheus + Grafana)"
helm upgrade --install kps "$KPS_CHART" \
  --namespace monitoring --create-namespace \
  -f k8s/monitoring/monitoring-values.yaml \
  --wait --timeout 10m

# --- 5. Bookinfo ------------------------------------------------------------
log "Deploying Bookinfo"
kubectl apply -f k8s/app/bookinfo/bookinfo-thesis.yaml
for d in details-v1 ratings-v1 reviews-v1 reviews-v2 reviews-v3 productpage-v1; do
  kubectl -n bookinfo rollout status deployment/"$d" --timeout=5m
done

# --- 5b. autoscaling plumbing (Step 3) --------------------------------------
# PodMonitor: Prometheus scrapes productpage /metrics (request-rate source).
log "Applying productpage PodMonitor"
kubectl apply -f k8s/monitoring/podmonitor-productpage.yaml

# Prometheus Adapter: exposes http_requests_per_second as a custom HPA metric.
log "Installing prometheus-adapter"
helm upgrade --install adapter "$ADAPTER_CHART" \
  --namespace monitoring \
  -f k8s/monitoring/prometheus-adapter-values.yaml \
  --wait --timeout 5m
# NOTE: HPAs are NOT applied here. Choose one per experiment:
#   make hpa-cpu | make hpa-rps | make hpa-off

# --- 6. record IP ranges and versions ---------------------------------------
log "Recording pod IP ranges per role -> cluster/testbed-ips.env"
cidr() { kubectl get nodes -l "testbed/role=$1" -o jsonpath='{.items[0].spec.podCIDR}'; }
{
  echo "# Generated by cluster/setup.sh on $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "APP_CIDR=$(cidr app)"
  echo "LEGIT_CIDR=$(cidr legit-load)"
  echo "ATTACK_CIDR=$(cidr attack-load)"
  echo "MONITORING_CIDR=$(cidr monitoring)"
} > cluster/testbed-ips.env
cat cluster/testbed-ips.env

log "Recording tool and chart versions -> cluster/versions.txt"
{
  echo "# Testbed versions, recorded $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "kind:       $(kind version)"
  echo "kubectl:    $(kubectl version --client -o yaml | grep gitVersion | head -1 | awk '{print $2}')"
  echo "server:     $(kubectl version -o yaml | grep gitVersion | tail -1 | awk '{print $2}')"
  echo "helm:       $(helm version --short)"
  echo "docker:     ${CPUS} CPUs, ${MEM_GB} GB"
  echo
  helm list -A
} > cluster/versions.txt
cat cluster/versions.txt

# --- 7. verify --------------------------------------------------------------
"$ROOT/cluster/verify.sh"
