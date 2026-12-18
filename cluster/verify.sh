#!/usr/bin/env bash
# Checks that the testbed is ready for experiments:
#   1. Client-IP check: an app pod must see the REAL pod IP of the
#      legit-load and attack-load nodes (the detector proxy relies on this).
# SeatSurge has its own end-to-end test: make test.
# The temporary "ipcheck" namespace is deleted at the end to free memory.
set -euo pipefail

say() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }

say "Client-IP check"
kubectl apply -f - >/dev/null <<'YAML'
apiVersion: v1
kind: Namespace
metadata:
  name: ipcheck
---
apiVersion: v1
kind: Pod
metadata:
  name: whoami
  namespace: ipcheck
  labels: { app: whoami }
spec:
  nodeSelector: { testbed/role: app }
  containers:
    - name: whoami
      image: traefik/whoami:v1.10
      args: ["--port", "8080"]
---
apiVersion: v1
kind: Service
metadata:
  name: whoami
  namespace: ipcheck
spec:
  selector: { app: whoami }
  ports:
    - { port: 80, targetPort: 8080 }
---
apiVersion: v1
kind: Pod
metadata:
  name: curl-legit
  namespace: ipcheck
spec:
  nodeSelector: { testbed/role: legit-load }
  containers:
    - { name: curl, image: "curlimages/curl:8.10.1", command: ["sleep", "600"] }
---
apiVersion: v1
kind: Pod
metadata:
  name: curl-attack
  namespace: ipcheck
spec:
  nodeSelector: { testbed/role: attack-load }
  containers:
    - { name: curl, image: "curlimages/curl:8.10.1", command: ["sleep", "600"] }
YAML
kubectl -n ipcheck wait --for=condition=Ready pod --all --timeout=180s >/dev/null

ok=1
for who in legit attack; do
  pod_ip=$(kubectl -n ipcheck get pod "curl-$who" -o jsonpath='{.status.podIP}')
  # A new pod's route to a new Service can need a minute on fresh cloud nodes
  # (GKE: curl exit 7). Try for up to 2 minutes before calling it a failure.
  seen=""
  for try in $(seq 1 24); do
    seen=$(kubectl -n ipcheck exec "curl-$who" -- curl -s --max-time 5 http://whoami.ipcheck.svc/ 2>/dev/null \
           | awk '/^RemoteAddr:/ {print $2}' | cut -d: -f1) || true
    [ -n "$seen" ] && break
    sleep 5
  done
  if [ "$seen" = "$pod_ip" ]; then res="OK"; else res="MISMATCH"; ok=0; fi
  printf '  %-7s pod IP %-15s app saw %-15s %s\n' "$who" "$pod_ip" "$seen" "$res"
done

kubectl delete namespace ipcheck --wait=false >/dev/null

say "Done"
if [ "$ok" = 1 ]; then
  echo "Testbed OK: the app node sees real client IPs."
  echo "Next: SeatSurge (deployed automatically by make up)"
else
  echo "Something needs attention (see MISMATCH above)."
  exit 1
fi
