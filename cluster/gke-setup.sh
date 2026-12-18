#!/usr/bin/env bash
# Create the thesis testbed on Google Kubernetes Engine (GKE) - the cloud twin
# of cluster/setup.sh (kind). SeatSurge is deployed afterwards (see "make gke-up").
#   1. Artifact Registry repository for our images
#   2. zonal GKE Standard cluster with one node per role (same labels as kind):
#        monitoring  e2-standard-4 (default pool; also runs kube-system pods)
#        app         e2-standard-16 (cloud vCPUs are slower than the Mac's cores;
#                    MySQL gets 4 vCPU here, see make gke-deploy)
#        legit-load  e2-standard-4
#        attack-load e2-standard-4
#      All on-demand (no Spot): if a load node were replaced, its pod IP range
#      would change and the attacker/legit labels of a run would be wrong.
#   3. kube-prometheus-stack + prometheus-adapter (same pinned charts and values
#      as kind). metrics-server is NOT installed: GKE already runs its own.
#   4. record pod IP ranges and versions, then run verify.sh (client-IP check)
#
# Costs money while the cluster exists (~0.8 EUR/hour). Delete it after every
# session: make gke-down.
# LAB USE ONLY: all attack traffic stays inside this cluster (*.svc.cluster.local).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

PROJECT="${GKE_PROJECT:-$(gcloud config get-value project 2>/dev/null || true)}"
REGION="${GKE_REGION:-europe-west4}"
ZONE="${GKE_ZONE:-europe-west4-a}"
CLUSTER="${GKE_CLUSTER:-ai-ddos-gke}"
REPO=thesis
DISK=(--disk-type pd-balanced --disk-size 50)

log() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
die() { printf '\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }

# --- 0. prerequisites -------------------------------------------------------
log "Checking prerequisites"
for tool in gcloud kubectl helm; do
  command -v "$tool" >/dev/null 2>&1 || die "'$tool' not found."
done
command -v gke-gcloud-auth-plugin >/dev/null 2>&1 \
  || die "gke-gcloud-auth-plugin missing. Run: gcloud components install gke-gcloud-auth-plugin"
[ -n "$PROJECT" ] || die "no Google Cloud project. Run: gcloud config set project <id>"
gcloud billing projects describe "$PROJECT" --format='value(billingEnabled)' 2>/dev/null | grep -qi true \
  || die "billing is not enabled for project $PROJECT"
echo "project $PROJECT   zone $ZONE   cluster $CLUSTER"

# --- 1. Artifact Registry ---------------------------------------------------
if ! gcloud artifacts repositories describe "$REPO" --location "$REGION" >/dev/null 2>&1; then
  log "Creating Artifact Registry repository $REPO ($REGION)"
  gcloud artifacts repositories create "$REPO" --repository-format=docker --location "$REGION" \
    --description="Thesis testbed images"
fi

# --- 2. cluster + node pools ------------------------------------------------
if gcloud container clusters describe "$CLUSTER" --zone "$ZONE" >/dev/null 2>&1; then
  log "GKE cluster '$CLUSTER' already exists, reusing it"
else
  log "Creating GKE cluster '$CLUSTER' (zonal, ~5 min)"
  # SYSTEM logging/monitoring only and no Managed Prometheus: we run our own
  # Prometheus, and app logs in Cloud Logging would only add cost.
  gcloud container clusters create "$CLUSTER" --zone "$ZONE" --release-channel regular \
    --num-nodes 1 --machine-type e2-standard-4 "${DISK[@]}" \
    --node-labels testbed/role=monitoring \
    --enable-ip-alias --logging SYSTEM --monitoring SYSTEM --no-enable-managed-prometheus
fi
pool() {   # pool <role> <machine type>
  if ! gcloud container node-pools describe "$1" --cluster "$CLUSTER" --zone "$ZONE" >/dev/null 2>&1; then
    log "Node pool $1 ($2)"
    gcloud container node-pools create "$1" --cluster "$CLUSTER" --zone "$ZONE" \
      --num-nodes 1 --machine-type "$2" "${DISK[@]}" --node-labels "testbed/role=$1"
  fi
}
pool app e2-standard-16
pool legit-load e2-standard-4
pool attack-load e2-standard-4

gcloud container clusters get-credentials "$CLUSTER" --zone "$ZONE"
kubectl wait --for=condition=Ready nodes --all --timeout=300s
kubectl get nodes -L testbed/role,node.kubernetes.io/instance-type

# --- 3. Helm charts (same pinned versions as kind) --------------------------
KPS_VERSION="92.3.0"
ADAPTER_VERSION="5.3.0"
CHART_CACHE="$ROOT/cluster/.cache"
mkdir -p "$CHART_CACHE"
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts >/dev/null 2>&1 || true
helm repo update >/dev/null 2>&1 || true
fetch_chart() {   # fetch_chart <name> <version> <repo/chart> <oci ref>  -> path of the .tgz
  local file="$CHART_CACHE/$1-$2.tgz" attempt
  [ -f "$file" ] && ! tar -tzf "$file" >/dev/null 2>&1 && rm -f "$file"
  for attempt in 1 2 3; do
    [ -f "$file" ] && break
    helm pull "$4" --version "$2" -d "$CHART_CACHE" >/dev/null 2>&1 && continue
    helm pull "$3" --version "$2" -d "$CHART_CACHE" >/dev/null 2>&1 && continue
    sleep 15
  done
  tar -tzf "$file" >/dev/null 2>&1 || die "could not download chart $1 $2"
  echo "$file"
}
KPS_CHART=$(fetch_chart kube-prometheus-stack "$KPS_VERSION" prometheus-community/kube-prometheus-stack \
  oci://ghcr.io/prometheus-community/charts/kube-prometheus-stack)
ADAPTER_CHART=$(fetch_chart prometheus-adapter "$ADAPTER_VERSION" prometheus-community/prometheus-adapter \
  oci://ghcr.io/prometheus-community/charts/prometheus-adapter)

log "Installing kube-prometheus-stack (Prometheus + Grafana)"
helm upgrade --install kps "$KPS_CHART" --namespace monitoring --create-namespace \
  -f k8s/monitoring/monitoring-values.yaml --wait --timeout 10m
log "Installing prometheus-adapter"
helm upgrade --install adapter "$ADAPTER_CHART" --namespace monitoring \
  -f k8s/monitoring/prometheus-adapter-values.yaml --wait --timeout 5m

# --- 4. record IP ranges and versions, verify --------------------------------
log "Recording pod IP ranges per role -> cluster/testbed-ips.env"
cidr() { kubectl get nodes -l "testbed/role=$1" -o jsonpath='{.items[0].spec.podCIDR}'; }
{
  echo "# Generated by cluster/gke-setup.sh on $(date -u +%Y-%m-%dT%H:%M:%SZ) (GKE $CLUSTER)"
  echo "APP_CIDR=$(cidr app)"
  echo "LEGIT_CIDR=$(cidr legit-load)"
  echo "ATTACK_CIDR=$(cidr attack-load)"
  echo "MONITORING_CIDR=$(cidr monitoring)"
} > cluster/testbed-ips.env
cat cluster/testbed-ips.env

log "Recording versions -> cluster/versions-gke.txt"
{
  echo "# GKE testbed versions, recorded $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "cluster:    $CLUSTER  zone $ZONE  project $PROJECT"
  echo "gcloud:     $(gcloud version 2>/dev/null | head -1)"
  echo "kubectl:    $(kubectl version --client -o yaml | grep gitVersion | head -1 | awk '{print $2}')"
  echo "server:     $(kubectl version -o yaml | grep gitVersion | tail -1 | awk '{print $2}')"
  echo "helm:       $(helm version --short)"
  echo
  kubectl get nodes -L testbed/role,node.kubernetes.io/instance-type
  echo
  helm list -A
} > cluster/versions-gke.txt
cat cluster/versions-gke.txt

# GKE runs a DNS cache on every node (node-local-dns). On a node that has just
# been created it needs a minute; until then name lookups from its pods time out.
log "Waiting for cluster DNS on all nodes"
kubectl -n kube-system rollout status daemonset/node-local-dns --timeout=5m 2>/dev/null || true
kubectl -n kube-system rollout status deploy/kube-dns --timeout=5m 2>/dev/null || true
sleep 30

# On nodes created a minute ago, network rules for new pods/services can still be
# settling (seen: curl exit 28 = DNS timeout, exit 7 = connection refused).
# Retry the client-IP check instead of guessing a longer wait.
for attempt in 1 2 3 4 5 6 7 8; do
  "$ROOT/cluster/verify.sh" && break
  [ "$attempt" = 8 ] && die "client-IP check failed 8 times - send the output above"
  echo "client-IP check not OK yet (attempt $attempt/8) - retrying in 45 s"
  kubectl delete namespace ipcheck --ignore-not-found --wait=true --timeout=2m >/dev/null 2>&1 || true
  sleep 45
done
