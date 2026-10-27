#!/usr/bin/env bash
# Delete the thesis kind cluster (all pods, data and Prometheus history).
set -euo pipefail
CLUSTER=ai-ddos-lab
read -r -p "Delete kind cluster '$CLUSTER' and all its data? [y/N] " answer
case "$answer" in
  y|Y) kind delete cluster --name "$CLUSTER" ;;
  *)   echo "Cancelled." ;;
esac
