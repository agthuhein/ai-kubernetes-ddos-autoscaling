CLUSTER := ai-ddos-lab
export KUBECONFIG ?= $(HOME)/.kube/config

.PHONY: help cluster verify teardown grafana prometheus app status \
        normal flashcrowd attack calibrate loadgen-clean

help:
	@echo "Step 1 - testbed"
	@echo "  make cluster     - create kind cluster, monitoring, Bookinfo, then verify"
	@echo "  make verify      - re-run client-IP and HTTP checks"
	@echo "  make status      - show nodes and pods"
	@echo "  make grafana     - port-forward Grafana to http://localhost:3000"
	@echo "  make prometheus  - port-forward Prometheus to http://localhost:9090"
	@echo "  make app         - port-forward productpage to http://localhost:9080/productpage"
	@echo "  make teardown    - delete the kind cluster"
	@echo "Step 2 - traffic (override via ARGS, e.g. make attack ARGS=\"RATE=1000 DURATION=3m\")"
	@echo "  make normal      - legitimate baseline load   (legit-load node)"
	@echo "  make flashcrowd  - legitimate flash crowd      (legit-load node)"
	@echo "  make attack      - HTTP flood, lab only        (attack-load node)"
	@echo "  make calibrate   - ramp to find one pod's capacity (legit-load node)"
	@echo "  make loadgen-clean - delete finished k6 jobs"

cluster:
	./cluster/setup.sh

verify:
	./cluster/verify.sh

status:
	kubectl get nodes -L testbed/role
	kubectl get pods -A -o wide

grafana:
	@echo "Grafana: http://localhost:3000  user: admin  password: $$(kubectl -n monitoring get secret kps-grafana -o jsonpath='{.data.admin-password}' | base64 --decode)"
	kubectl -n monitoring port-forward svc/kps-grafana 3000:80

prometheus:
	kubectl -n monitoring port-forward svc/kps-prometheus 9090:9090

app:
	kubectl -n bookinfo port-forward svc/productpage 9080:9080

teardown:
	./cluster/teardown.sh

# Step 2 traffic shortcuts. Override k6 env vars through ARGS, e.g.
#   make normal ARGS="RATE=50 DURATION=3m"
#   make attack ARGS="RATE=1000 DURATION=5m"
ARGS ?=
normal:
	./loadgen/run-k6.sh users-normal.js      legit-load  $(ARGS)
flashcrowd:
	./loadgen/run-k6.sh users-flashcrowd.js  legit-load  $(ARGS)
attack:
	./loadgen/run-k6.sh attack-http-flood.js attack-load $(ARGS)
calibrate:
	./loadgen/run-k6.sh calibrate.js         legit-load  $(ARGS)
loadgen-clean:
	kubectl -n loadgen delete jobs -l app=k6 --ignore-not-found
