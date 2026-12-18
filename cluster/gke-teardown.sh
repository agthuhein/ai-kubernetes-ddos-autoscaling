#!/usr/bin/env bash
# Delete the GKE testbed so it costs nothing between sessions.
#   1. delete the seatsurge namespace first: this also deletes the MySQL volume
#      (a Persistent Disk that would otherwise stay and keep costing money)
#   2. delete the cluster (all nodes and their boot disks)
#   3. list anything that is still billed (disks, load balancer IPs)
# The images in Artifact Registry are kept (a few GB, a few cents per month);
# remove them too with: GKE_DELETE_IMAGES=true make gke-down
set -euo pipefail

PROJECT="${GKE_PROJECT:-$(gcloud config get-value project 2>/dev/null || true)}"
REGION="${GKE_REGION:-europe-west4}"
ZONE="${GKE_ZONE:-europe-west4-a}"
CLUSTER="${GKE_CLUSTER:-ai-ddos-gke}"

log() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }

if gcloud container clusters describe "$CLUSTER" --zone "$ZONE" >/dev/null 2>&1; then
  gcloud container clusters get-credentials "$CLUSTER" --zone "$ZONE" >/dev/null 2>&1 || true
  log "Deleting namespaces seatsurge + loadgen (frees the MySQL disk)"
  kubectl delete namespace seatsurge loadgen --ignore-not-found --wait=true --timeout=5m || true
  log "Deleting GKE cluster '$CLUSTER' (~5 min)"
  gcloud container clusters delete "$CLUSTER" --zone "$ZONE" --quiet
else
  echo "cluster '$CLUSTER' does not exist"
fi

if [ "${GKE_DELETE_IMAGES:-false}" = true ]; then
  log "Deleting the Artifact Registry repository 'thesis'"
  gcloud artifacts repositories delete thesis --location "$REGION" --quiet || true
fi

log "Still billed in project $PROJECT (should be empty):"
echo "disks:";       gcloud compute disks list --format='table(name,zone.basename(),sizeGb)' 2>/dev/null
echo "addresses:";   gcloud compute addresses list --format='table(name,region.basename(),address)' 2>/dev/null
echo "instances:";   gcloud compute instances list --format='table(name,zone.basename(),status)' 2>/dev/null
echo
echo "If a disk or instance is listed above, delete it in the console (Compute Engine) or ask for help."
