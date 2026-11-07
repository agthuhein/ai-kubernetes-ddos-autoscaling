#!/usr/bin/env bash
# =============================================================================
# SeatSurge - bring the app up in the kind cluster with ONE command.
#
#   app/scripts/seatsurge.sh up       build images + deploy everything (+ test)
#   app/scripts/seatsurge.sh build    build images and load them into kind
#   app/scripts/seatsurge.sh deploy   deploy / update everything in the cluster
#   app/scripts/seatsurge.sh test     quick end-to-end test through the gateway
#   app/scripts/seatsurge.sh status   show pods
#   app/scripts/seatsurge.sh forward  gateway -> http://localhost:18080 (Postman)
#   app/scripts/seatsurge.sh down     delete the seatsurge namespace (app + data)
#
# Safe to run again: existing secrets and data are kept.
# Needs the cluster from "make lab" (includes the ddos-proxy image).
# =============================================================================
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"

CLUSTER="${CLUSTER:-ai-ddos-lab}"
NS=seatsurge
K8S=k8s/app/seatsurge
SERVICES="event-service user-service"     # booking-service is added in M4

step() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
ok()   { printf '\033[1;32m    %s\033[0m\n' "$*"; }
fail() { printf '\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }

require_cluster() {
  kubectl get nodes >/dev/null 2>&1 || fail "cluster not reachable - run 'make lab' first"
}

# ---------------------------------------------------------------------------
build() {
  require_cluster
  for svc in $SERVICES; do
    step "Build image seatsurge/$svc:v1"
    docker build -t "seatsurge/$svc:v1" "app/backend/$svc"
    step "Load seatsurge/$svc:v1 into kind"
    kind load docker-image "seatsurge/$svc:v1" --name "$CLUSTER"
  done
}

# ---------------------------------------------------------------------------
create_secrets() {
  # Random passwords, created only once (kept on later runs).
  if ! kubectl -n $NS get secret mysql-credentials >/dev/null 2>&1; then
    kubectl -n $NS create secret generic mysql-credentials \
      --from-literal=root-password="$(openssl rand -hex 16)" \
      --from-literal=events-password="$(openssl rand -hex 16)" \
      --from-literal=users-password="$(openssl rand -hex 16)"
    ok "secret mysql-credentials created"
  else
    ok "secret mysql-credentials exists (kept)"
  fi
  if ! kubectl -n $NS get secret jwt-secret >/dev/null 2>&1; then
    kubectl -n $NS create secret generic jwt-secret --from-literal=secret="$(openssl rand -hex 32)"
    ok "secret jwt-secret created"
  else
    ok "secret jwt-secret exists (kept)"
  fi
}

# Run SQL as root inside the MySQL pod (over TCP = the real server, not the
# temporary one MySQL uses while it runs its first-start scripts).
mysql_root() {
  kubectl -n $NS exec -i mysql-0 -- sh -c 'mysql -h127.0.0.1 -uroot -p"$MYSQL_ROOT_PASSWORD" --silent "$@"' -- "$@"
}

wait_for_databases() {
  step "Wait until MySQL has finished loading the seed data"
  for _ in $(seq 1 60); do
    if mysql_root -e "SELECT 1 FROM events.event LIMIT 1; SELECT 1 FROM users.user_account LIMIT 1;" >/dev/null 2>&1; then
      ok "events and users databases ready"
      return
    fi
    sleep 5
  done
  fail "databases not ready after 5 minutes (kubectl -n $NS logs mysql-0)"
}

set_service_passwords() {
  # The service users must have the passwords stored in the Secret.
  local events_pw users_pw
  events_pw=$(kubectl -n $NS get secret mysql-credentials -o jsonpath='{.data.events-password}' | base64 --decode)
  users_pw=$(kubectl -n $NS get secret mysql-credentials -o jsonpath='{.data.users-password}' | base64 --decode)
  mysql_root -e "ALTER USER 'events_svc'@'%' IDENTIFIED BY '$events_pw';
                 ALTER USER 'users_svc'@'%'  IDENTIFIED BY '$users_pw';"
  ok "service users use the passwords from the Secret"
}

deploy() {
  require_cluster

  step "Namespace + secrets"
  kubectl apply -f $K8S/00-namespace.yaml >/dev/null
  create_secrets

  step "MySQL (first start runs app/db/*.sql once)"
  kubectl -n $NS create configmap mysql-init \
    --from-file=app/db/events-db.sql --from-file=app/db/users-db.sql \
    --dry-run=client -o yaml | kubectl apply -f - >/dev/null
  kubectl apply -f $K8S/10-mysql.yaml >/dev/null
  kubectl -n $NS rollout status statefulset/mysql --timeout=300s
  wait_for_databases
  set_service_passwords

  step "Services"
  kubectl apply -f $K8S/20-event-service.yaml >/dev/null
  kubectl apply -f $K8S/40-user-service.yaml >/dev/null
  kubectl apply -f $K8S/90-podmonitor-event-service.yaml >/dev/null
  for svc in $SERVICES; do
    kubectl -n $NS rollout restart deploy/"$svc" >/dev/null     # pick up freshly built images
  done
  for svc in $SERVICES; do
    kubectl -n $NS rollout status deploy/"$svc" --timeout=300s
  done

  step "Gateway (detector proxy + Nginx)"
  kubectl -n $NS create configmap gateway-nginx --from-file=default.conf=app/gateway/default.conf \
    --dry-run=client -o yaml | kubectl apply -f - >/dev/null
  local attack_cidr
  attack_cidr=$(kubectl get node -l testbed/role=attack-load -o jsonpath='{.items[0].spec.podCIDR}')
  ok "attack node range: $attack_cidr"
  # put the real attack range into the manifest, then apply
  sed "s#0.0.0.0/32#$attack_cidr#" $K8S/30-gateway.yaml | kubectl apply -f - >/dev/null
  kubectl -n $NS rollout restart deploy/gateway >/dev/null
  kubectl -n $NS rollout status deploy/gateway --timeout=180s

  status
}

# ---------------------------------------------------------------------------
status() {
  step "Pods in $NS"
  kubectl -n $NS get pods -o wide
}

test_api() {
  require_cluster
  step "End-to-end test from the legit-load node through the gateway"
  kubectl -n $NS delete pod ss-test --ignore-not-found >/dev/null 2>&1 || true
  kubectl -n $NS run ss-test --rm -i --restart=Never --image=curlimages/curl:8.11.1 \
    --overrides='{"spec":{"nodeSelector":{"testbed/role":"legit-load"}}}' -- sh -c '
      G=http://gateway
      check() { if [ "$2" = "$3" ]; then echo "  PASS  $1 ($2)"; else echo "  FAIL  $1 (got $2, expected $3)"; FAILED=1; fi; }
      FAILED=0

      code=$(curl -s -o /dev/null -w "%{http_code}" "$G/api/events?size=1");          check "list events"     "$code" 200
      code=$(curl -s -o /dev/null -w "%{http_code}" "$G/api/events/search?q=wolves"); check "search events"   "$code" 200
      code=$(curl -s -o /dev/null -w "%{http_code}" "$G/api/venues");                 check "list venues"     "$code" 200

      body=$(curl -s -X POST "$G/api/auth/login" -H "Content-Type: application/json" \
             -d "{\"email\":\"user1@seatsurge.test\",\"password\":\"SeatSurge#2026\"}")
      token=$(echo "$body" | sed -n "s/.*\"token\":\"\([^\"]*\)\".*/\1/p")
      if [ -n "$token" ]; then check "login" 200 200; else check "login" "no token" 200; fi

      code=$(curl -s -o /dev/null -w "%{http_code}" -H "Authorization: Bearer $token" "$G/api/users/me")
      check "my profile (token)" "$code" 200
      code=$(curl -s -o /dev/null -w "%{http_code}" -X POST "$G/internal/events/1/reserve")
      check "internal API hidden" "$code" 404

      [ "$FAILED" = 0 ] && echo "  ALL CHECKS PASSED" || { echo "  SOME CHECKS FAILED"; exit 1; }
    '
}

forward() {
  step "Gateway -> http://localhost:18080   (Postman environment: SeatSurge - k8s)   Ctrl+C to stop"
  kubectl -n $NS port-forward svc/gateway 18080:80
}

down() {
  step "Delete namespace $NS (app, database data, secrets)"
  kubectl delete namespace $NS --ignore-not-found
}

# ---------------------------------------------------------------------------
case "${1:-}" in
  up)      build; deploy; test_api ;;
  build)   build ;;
  deploy)  deploy ;;
  test)    test_api ;;
  status)  status ;;
  forward) forward ;;
  down)    down ;;
  *) echo "usage: $0 up|build|deploy|test|status|forward|down"; exit 1 ;;
esac
