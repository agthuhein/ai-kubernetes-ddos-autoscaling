#!/usr/bin/env bash
# Turn the detector proxy sidecar on or off.
#   sidecar.sh on   - route productpage through the proxy, scrape it, load adapter rules
#   sidecar.sh off  - back to plain productpage (bookinfo-thesis.yaml)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"
ACTION="${1:-}"

case "$ACTION" in
  on)
    # Use the real attacker CIDR recorded by cluster/setup.sh.
    ATTACK_CIDR="10.244.1.0/24"
    if [ -f cluster/testbed-ips.env ]; then
      # shellcheck source=/dev/null
      source cluster/testbed-ips.env
    fi
    echo "Using ATTACK_CIDR=$ATTACK_CIDR"

    # Apply the proxied productpage with the correct attacker range
    # (replace just the quoted IP, preserving YAML indentation).
    sed "s#\"10.244.1.0/24\"#\"$ATTACK_CIDR\"#" \
      k8s/sidecar/productpage-proxied.yaml | kubectl apply -f -

    # Scrape the proxy's metrics.
    kubectl apply -f k8s/monitoring/podmonitor-proxy.yaml

    # Load the legit/attack adapter rules and restart the adapter to pick them up.
    helm upgrade adapter prometheus-community/prometheus-adapter \
      -n monitoring -f k8s/monitoring/prometheus-adapter-values.yaml
    kubectl -n monitoring rollout restart deploy/adapter-prometheus-adapter
    kubectl -n monitoring rollout status  deploy/adapter-prometheus-adapter

    kubectl -n bookinfo rollout status deploy/productpage-v1
    echo "Sidecar ON. Now: make hpa-legit  (scale on legitimate traffic only)."
    ;;

  off)
    kubectl apply -f k8s/app/bookinfo/bookinfo-thesis.yaml
    kubectl delete -f k8s/monitoring/podmonitor-proxy.yaml --ignore-not-found
    kubectl -n bookinfo rollout status deploy/productpage-v1
    echo "Sidecar OFF. productpage is plain again."
    ;;

  *)
    echo "usage: $0 on|off"; exit 1;;
esac
