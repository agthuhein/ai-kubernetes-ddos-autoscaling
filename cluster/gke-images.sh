#!/usr/bin/env bash
# Build the testbed images for GKE (x86 / linux/amd64) and push them to
# Artifact Registry. The Mac builds ARM images for kind; GKE e2 machines are
# x86, so we cross-build with docker buildx. Same Dockerfiles and same tags as
# kind, only with the registry in front:
#   <region>-docker.pkg.dev/<project>/thesis/seatsurge/<svc>:v1
#   .../ddos-proxy:v1   .../lucid-detector:v1 (public model, Exp 4)
#   .../lucid-detector:v2 (adapted model, Exp 5/6)   .../lucid-detector:v3 (clean model)   .../lucid-detector:v4 (cloud model)
# Public images (mysql, nginx, grafana/k6, curl) are pulled from Docker Hub as usual.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

PROJECT="${GKE_PROJECT:-$(gcloud config get-value project 2>/dev/null || true)}"
REGION="${GKE_REGION:-europe-west4}"
REG="$REGION-docker.pkg.dev/$PROJECT/thesis"
BUILDER=thesis-amd64

log() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
die() { printf '\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }

[ -n "$PROJECT" ] || die "no Google Cloud project. Run: gcloud config set project <id>"
docker info >/dev/null 2>&1 || die "Docker is not running. Start Docker Desktop."
gcloud auth configure-docker "$REGION-docker.pkg.dev" --quiet >/dev/null
# a buildx builder that can cross-build and push (created once)
docker buildx inspect "$BUILDER" >/dev/null 2>&1 \
  || docker buildx create --name "$BUILDER" --driver docker-container >/dev/null

build() {   # build <name:tag> <docker build args...>
  log "Build + push $REG/$1 (linux/amd64)"
  local tag=$1; shift
  docker buildx build --builder "$BUILDER" --platform linux/amd64 -t "$REG/$tag" --push "$@"
}

build ddos-proxy:v1 sidecar/proxy
build lucid-sidecar:v1 sidecar/lucid   # capture image for make lucid-record on GKE
for svc in event-service user-service booking-service; do
  build "seatsurge/$svc:v1" "app/backend/$svc"
done
for v in "v1 model-public" "v2 model-adapted" "v3 model-clean" "v4 model-cloud"; do
  set -- $v
  if [ -f "sidecar/lucid/$2/weights.npz" ]; then
    build "lucid-detector:$1" -f sidecar/lucid/Dockerfile.detector --build-arg "MODEL_DIR=$2" sidecar/lucid
  else
    echo "  (skip lucid-detector:$1 - sidecar/lucid/$2/weights.npz not found)"
  fi
done

log "Images in $REG"
gcloud artifacts docker images list "$REG" --format='value(package)' | sort -u
