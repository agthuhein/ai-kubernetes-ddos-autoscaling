CLUSTER := ai-ddos-lab
export KUBECONFIG ?= $(HOME)/.kube/config

.PHONY: help cluster verify teardown grafana prometheus app status \
        normal flashcrowd attack calibrate loadgen-clean \
        hpa-cpu hpa-rps hpa-naive hpa-legit hpa-off hpa-watch metric-check \
        proxy-build sidecar-on sidecar-off \
        lab watch exp1 exp2 exp3 exp4 exp4-all results \
        up ss-up ss-build ss-deploy ss-test ss-status ss-forward ss-down

help:
	@echo "QUICK START (one command each)"
	@echo "  make lab         - create cluster + build proxy + sidecar on (once)"
	@echo "  make watch       - live view of HPA + pods (2nd terminal)"
	@echo "  make exp1        - Exp 1 baseline (legit only)            ~12 min"
	@echo "  make exp2        - Exp 2 naive HPA under attack           ~22 min"
	@echo "  make exp3        - Exp 3 perfect detector                 ~22 min"
	@echo "  make exp4 NOISE=0.10 - Exp 4 imperfect detector (one error rate)"
	@echo "  make exp4-all    - Exp 4 at 5, 10 and 20 percent errors"
	@echo "  make results     - list finished runs"
	@echo ""
	@echo "SEATSURGE (own microservice app)"
	@echo "  make up          - EVERYTHING from zero: cluster + monitoring + Bookinfo + SeatSurge"
	@echo "  make ss-up       - SeatSurge only: build images + deploy + test (cluster must exist)"
	@echo "  make ss-test     - end-to-end test through the gateway"
	@echo "  make ss-status   - show SeatSurge pods"
	@echo "  make ss-forward  - gateway -> http://localhost:18080 (Postman: SeatSurge - k8s)"
	@echo "  make ss-build / make ss-deploy / make ss-down"
	@echo ""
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
	@echo "Step 3 - autoscaling (apply ONE HPA at a time)"
	@echo "  make hpa-rps     - scale on TOTAL request rate (naive)"
	@echo "  make hpa-cpu     - scale on CPU (baseline)"
	@echo "  make hpa-naive   - scale on TOTAL rate seen by the proxy (Exp 2, needs sidecar-on)"
	@echo "  make hpa-legit   - scale on LEGITIMATE request rate (needs sidecar-on)"
	@echo "  make hpa-off     - remove the HPA (back to fixed 1 replica)"
	@echo "  make hpa-watch   - live view of the HPA + productpage pods"
	@echo "  make metric-check - check the RPS custom metric is available"
	@echo "Step 4 - detector proxy sidecar (oracle)"
	@echo "  make proxy-build - build the proxy image and load it into kind"
	@echo "  make sidecar-on  - route productpage through the proxy + load adapter rules"
	@echo "  make sidecar-off - back to plain productpage"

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

# Step 3 autoscaling. Only one HPA may target productpage at a time, so each
# target removes the other first.
# Only one HPA may target productpage at a time, so each removes the others.
hpa-rps:
	kubectl -n bookinfo delete -f k8s/autoscaling/hpa-cpu.yaml -f k8s/autoscaling/hpa-legit-rps.yaml -f k8s/autoscaling/hpa-naive.yaml --ignore-not-found
	kubectl -n bookinfo apply  -f k8s/autoscaling/hpa-rps.yaml
hpa-cpu:
	kubectl -n bookinfo delete -f k8s/autoscaling/hpa-rps.yaml -f k8s/autoscaling/hpa-legit-rps.yaml -f k8s/autoscaling/hpa-naive.yaml --ignore-not-found
	kubectl -n bookinfo apply  -f k8s/autoscaling/hpa-cpu.yaml
hpa-naive:
	kubectl -n bookinfo delete -f k8s/autoscaling/hpa-rps.yaml -f k8s/autoscaling/hpa-cpu.yaml -f k8s/autoscaling/hpa-legit-rps.yaml --ignore-not-found
	kubectl -n bookinfo apply  -f k8s/autoscaling/hpa-naive.yaml
hpa-legit:
	kubectl -n bookinfo delete -f k8s/autoscaling/hpa-rps.yaml -f k8s/autoscaling/hpa-cpu.yaml -f k8s/autoscaling/hpa-naive.yaml --ignore-not-found
	kubectl -n bookinfo apply  -f k8s/autoscaling/hpa-legit-rps.yaml
hpa-off:
	kubectl -n bookinfo delete -f k8s/autoscaling/hpa-rps.yaml -f k8s/autoscaling/hpa-cpu.yaml -f k8s/autoscaling/hpa-legit-rps.yaml -f k8s/autoscaling/hpa-naive.yaml --ignore-not-found
hpa-watch:
	watch -n2 'kubectl -n bookinfo get hpa,pods -l app=productpage'

# Step 4 - detector proxy sidecar
proxy-build:
	docker build -t ddos-proxy:v1 sidecar/proxy
	kind load docker-image ddos-proxy:v1 --name $(CLUSTER)
sidecar-on:
	./k8s/sidecar/sidecar.sh on
sidecar-off:
	./k8s/sidecar/sidecar.sh off
metric-check:
	@echo "Custom metric (should list http_requests_per_second):"
	@kubectl get --raw "/apis/custom.metrics.k8s.io/v1beta1/namespaces/bookinfo/pods/*/http_requests_per_second" | head -c 800; echo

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

# ---------------------------------------------------------------------------
# One-command experiments (experiments/run-experiment.sh)
# ---------------------------------------------------------------------------
NOISE ?= 0.10
lab:
	./cluster/setup.sh
	$(MAKE) proxy-build
	./k8s/sidecar/sidecar.sh on
watch:
	watch -n2 'kubectl -n bookinfo get hpa productpage; echo; kubectl -n bookinfo get pods -l app=productpage; echo; kubectl top pods -n bookinfo 2>/dev/null'
exp1:
	./experiments/run-experiment.sh exp1
exp2:
	./experiments/run-experiment.sh exp2
exp3:
	./experiments/run-experiment.sh exp3
exp4:
	NOISE=$(NOISE) ./experiments/run-experiment.sh exp4
exp4-all:
	NOISE=0.05 ./experiments/run-experiment.sh exp4
	NOISE=0.10 ./experiments/run-experiment.sh exp4
	NOISE=0.20 ./experiments/run-experiment.sh exp4
results:
	@ls -1t experiments/results/ 2>/dev/null || echo "no results yet"

# ---------------------------------------------------------------------------
# SeatSurge (own microservice app) - app/scripts/seatsurge.sh
# ---------------------------------------------------------------------------
up:
	$(MAKE) lab
	$(MAKE) ss-up
ss-up:
	./app/scripts/seatsurge.sh up
ss-build:
	./app/scripts/seatsurge.sh build
ss-deploy:
	./app/scripts/seatsurge.sh deploy
ss-test:
	./app/scripts/seatsurge.sh test
ss-status:
	./app/scripts/seatsurge.sh status
ss-forward:
	./app/scripts/seatsurge.sh forward
ss-down:
	./app/scripts/seatsurge.sh down
