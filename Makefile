# =============================================================================
# Thesis lab: Kubernetes HPA under DDoS, on the SeatSurge microservice app.
# Run "make" or "make help" for the list of commands.
# Lab use only: all attack traffic stays inside the local kind cluster.
# =============================================================================
CLUSTER := ai-ddos-lab
export KUBECONFIG ?= $(HOME)/.kube/config

# HPA target for event-service (req/s per pod), from calibration with the
# full traffic mix:  PROFILE=users make calibrate  -> "suggested HPA target"
EVENT_TARGET ?= 200
# Exp 2-4: attack peak = ATTACK_X * EVENT_TARGET req/s (HTTP flood, lab only)
ATTACK_X ?= 4
# Exp 4: detector error rate (both false positives and false negatives)
NOISE ?= 0.10
# Exp 6: per-IP rate limit (req/s per client IP)
LIMIT ?= 30
# Calibration: which service
SVC ?= event

.PHONY: help up lab teardown verify status grafana prometheus forward exp6a exp6b \
        build deploy test down proxy-build adapter-reload metric-check \
        calibrate watch exp1 exp2 exp3 exp4 exp4-all results diagnose loadgen-clean

help:
	@echo "DAILY"
	@echo "  make up          - everything from zero: cluster + monitoring + SeatSurge + test (~10 min)"
	@echo "  make teardown    - delete the cluster (end of the day)"
	@echo ""
	@echo "EXPERIMENTS (EVENT_TARGET=$(EVENT_TARGET) req/s per pod)"
	@echo "  make watch       - live view of the HPA + pods (2nd terminal)"
	@echo "  make exp1        - Exp 1 baseline, legit traffic only (~15 min)"
	@echo "  make exp2        - Exp 2 naive HPA under attack (~22 min)"
	@echo "  make exp3 / exp4 NOISE=0.10 / exp4-all  - with detector (perfect / imperfect)"
	@echo "  make exp6a / exp6b  - per-IP rate limit (LIMIT=$(LIMIT)): concentrated / distributed flood"
	@echo "  make results     - list finished runs"
	@echo "  make diagnose    - explain the newest run (or RUN=experiments/results/<folder>)"
	@echo "  make calibrate   - capacity of ONE pod (PROFILE=users for the full traffic mix)"
	@echo ""
	@echo "SEATSURGE"
	@echo "  make test        - end-to-end test through the gateway"
	@echo "  make status      - nodes and pods"
	@echo "  make forward     - gateway -> http://localhost:18080 (Postman: SeatSurge - k8s)"
	@echo "  make build / make deploy / make down"
	@echo ""
	@echo "TOOLS"
	@echo "  make grafana     - Grafana on http://localhost:3000"
	@echo "  make prometheus  - Prometheus on http://localhost:19090"
	@echo "  make proxy-build - rebuild the detector proxy and restart the gateway"
	@echo "  make adapter-reload / make metric-check / make verify / make loadgen-clean"

# --- lab -----------------------------------------------------------------------
up:
	./cluster/setup.sh
	$(MAKE) proxy-build
	./app/scripts/seatsurge.sh up
lab:
	./cluster/setup.sh
	$(MAKE) proxy-build
teardown:
	./cluster/teardown.sh
verify:
	./cluster/verify.sh
status:
	kubectl get nodes -L testbed/role
	kubectl -n seatsurge get pods -o wide

# --- SeatSurge (app/scripts/seatsurge.sh) ----------------------------------------
build:
	./app/scripts/seatsurge.sh build
deploy:
	./app/scripts/seatsurge.sh deploy
test:
	./app/scripts/seatsurge.sh test
forward:
	./app/scripts/seatsurge.sh forward
down:
	./app/scripts/seatsurge.sh down

# --- detector proxy + HPA metrics -------------------------------------------------
proxy-build:
	docker build -t ddos-proxy:v1 sidecar/proxy
	kind load docker-image ddos-proxy:v1 --name $(CLUSTER)
	@# restart the gateway (if deployed) so it uses the new proxy
	@kubectl -n seatsurge rollout restart deploy/gateway >/dev/null 2>&1 && \
	  kubectl -n seatsurge rollout status deploy/gateway || true
adapter-reload:
	helm upgrade adapter cluster/.cache/prometheus-adapter-5.3.0.tgz -n monitoring \
	  -f k8s/monitoring/prometheus-adapter-values.yaml
	kubectl -n monitoring rollout restart deploy/adapter-prometheus-adapter
	kubectl -n monitoring rollout status deploy/adapter-prometheus-adapter
metric-check:
	@echo "HPA metrics (req/s to event-service, measured by the detector proxy):"
	@printf "  total: "; kubectl get --raw "/apis/external.metrics.k8s.io/v1beta1/namespaces/seatsurge/seatsurge_total_requests_per_second?labelSelector=backend%3Devent" | grep -o '"value":"[^"]*"' || echo "not available"
	@printf "  legit: "; kubectl get --raw "/apis/external.metrics.k8s.io/v1beta1/namespaces/seatsurge/seatsurge_legit_requests_per_second?labelSelector=backend%3Devent" | grep -o '"value":"[^"]*"' || echo "not available"

# --- experiments (experiments/ss-run-experiment.sh) -----------------------------
watch:
	watch -n2 'kubectl -n seatsurge get hpa event-service 2>/dev/null; echo; kubectl -n seatsurge get pods -o wide; echo; kubectl top pods -n seatsurge 2>/dev/null'
# Exp 1 (legit only) and the attack experiments (Exp 2-4) have separate runners.
exp1:
	EVENT_TARGET=$(EVENT_TARGET) ./experiments/ss-run-experiment.sh exp1
exp2 exp3:
	EVENT_TARGET=$(EVENT_TARGET) ATTACK_X=$(ATTACK_X) ./experiments/ss-run-attack-experiment.sh $@
exp4:
	EVENT_TARGET=$(EVENT_TARGET) ATTACK_X=$(ATTACK_X) NOISE=$(NOISE) ./experiments/ss-run-attack-experiment.sh exp4
exp4-all:
	$(MAKE) exp4 NOISE=0.05
	$(MAKE) exp4 NOISE=0.10
	$(MAKE) exp4 NOISE=0.20
# Exp 6 (rate limiting) has its own runner too
exp6a exp6b:
	EVENT_TARGET=$(EVENT_TARGET) ATTACK_X=$(ATTACK_X) LIMIT=$(LIMIT) ./experiments/ss-run-ratelimit-experiment.sh $@
calibrate:
	./experiments/ss-calibrate.sh $(SVC)
results:
	@ls -1t experiments/results/ 2>/dev/null || echo "no results yet"
RUN ?= $(shell ls -td experiments/results/*/ 2>/dev/null | head -1)
diagnose:
	python3 experiments/ss-diagnose.py $(RUN)
loadgen-clean:
	kubectl -n loadgen delete jobs -l app=k6 --ignore-not-found

# --- monitoring -------------------------------------------------------------------
grafana:
	@echo "Grafana: http://localhost:3000  user: admin  password: $$(kubectl -n monitoring get secret kps-grafana -o jsonpath='{.data.admin-password}' | base64 --decode)"
	kubectl -n monitoring port-forward svc/kps-grafana 3000:80
prometheus:
	kubectl -n monitoring port-forward svc/kps-prometheus 19090:9090
