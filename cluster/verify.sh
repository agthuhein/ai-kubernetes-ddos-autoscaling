#!/usr/bin/env bash
# Step 1 checks. Passes only if:
#   - metrics-server returns pod CPU usage (needed by the HPA)
#   - the app sees each client's REAL pod IP (no SNAT)
#   - legit and attack clients come from their own node's IP range
#   - Bookinfo /productpage returns HTTP 200
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
[ -f cluster/testbed-ips.env ] || { echo "cluster/testbed-ips.env missing, run cluster/setup.sh first"; exit 1; }
# shellcheck source=/dev/null
source cluster/testbed-ips.env

ok()   { printf '  \033[1;32mOK\033[0m    %s\n' "$*"; }
fail() { printf '  \033[1;31mFAIL\033[0m  %s\n' "$*"; FAILED=1; }
FAILED=0

ip2int() { local IFS=.; read -r a b c d <<<"$1"; echo $(( (a<<24) + (b<<16) + (c<<8) + d )); }
in_cidr() {
  local ip=$1 net=${2%/*} bits=${2#*/}
  local mask=$(( (0xFFFFFFFF << (32 - bits)) & 0xFFFFFFFF ))
  [ $(( $(ip2int "$ip") & mask )) -eq $(( $(ip2int "$net") & mask )) ]
}

printf '\n\033[1;34m==> Step 1 verification\033[0m\n'

# metrics-server
if kubectl top pods -n bookinfo >/dev/null 2>&1; then
  ok "metrics-server reports pod CPU/memory"
else
  fail "metrics-server not ready yet (wait 1-2 minutes and run 'make verify' again)"
fi

# client-IP and HTTP checks
kubectl delete job -n testbed ipcheck-legit ipcheck-attack --ignore-not-found >/dev/null 2>&1 || true
kubectl apply -f cluster/ip-check.yaml >/dev/null
kubectl -n testbed rollout status deployment/whoami --timeout=3m >/dev/null
kubectl -n testbed wait --for=condition=complete job/ipcheck-legit job/ipcheck-attack --timeout=3m >/dev/null \
  || { fail "check jobs did not complete"; kubectl -n testbed get pods -o wide; exit 1; }

check_group() {
  local job=$1 name=$2 cidr=$3 out self seen code
  out=$(kubectl -n testbed logs "job/$job")
  self=$(echo "$out" | sed -n 's/^SELF=//p')
  seen=$(echo "$out" | sed -n 's/^WHOAMI=//p')
  code=$(echo "$out" | sed -n 's/^PRODUCTPAGE=//p')
  echo "  [$name] pod IP $self, app saw $seen, expected range $cidr, productpage HTTP $code"
  if [ -n "$seen" ] && [ "$seen" = "$self" ]; then ok "$name: app sees the real client IP"
  else fail "$name: app saw '$seen' instead of '$self' (source IP is being rewritten)"; fi
  if [ -n "$seen" ] && in_cidr "$seen" "$cidr"; then ok "$name: client IP is inside $cidr"
  else fail "$name: client IP '$seen' is not inside $cidr"; fi
  if [ "$code" = "200" ]; then ok "$name: Bookinfo /productpage returns 200"
  else fail "$name: Bookinfo /productpage returned '$code'"; fi
}
check_group ipcheck-legit  legit-load  "$LEGIT_CIDR"
check_group ipcheck-attack attack-load "$ATTACK_CIDR"

if [ "$LEGIT_CIDR" != "$ATTACK_CIDR" ]; then ok "legit and attack ranges are different"
else fail "legit and attack ranges are the same"; fi

echo
if [ "$FAILED" -eq 0 ]; then
  printf '\033[1;32mStep 1 PASSED.\033[0m Testbed is ready for Step 2 (traffic generators).\n'
else
  printf '\033[1;31mStep 1 FAILED.\033[0m Copy the output above and send it for help.\n'
  exit 1
fi
