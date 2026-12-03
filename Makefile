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
        calibrate watch exp1 exp2 exp3 exp4 exp4-all results diagnose loadgen-clean \
        lucid-image exp5-record exp5-record-all \
        lucid-image-local lucid-public-2017 lucid-public-2018 \
        lucid-2018-benign-list lucid-2018-benign-fetch lucid-public-2018-benign lucid-public-train \
        lucid-train-image lucid-train-check lucid-preprocess lucid-train lucid-test \
        lucid-detector-image lucid-lab-test exp5a exp5b exp5c exp5d exp5s \
        lucid-adapted-prep lucid-adapted-train lucid-adapted-test lucid-adapted-image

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
	@echo "  make lucid-image - Exp 5: build the LUCID capture/detector image into kind"
	@echo "  make exp5-record SCEN=train|train-blocked|test-a|test-b  - record LUCID data (~10 min)"
	@echo "  make exp5-record-all  - all 4 recordings (~40 min)"
	@echo "  make lucid-image-local / lucid-public-2017 / lucid-public-2018  - LUCID training data (public datasets)"
	@echo "  make lucid-2018-benign-list / -fetch / lucid-public-2018-benign / lucid-public-train  - 2018 benign machines + final training folder"
	@echo "  make lucid-train-image / lucid-train-check / lucid-preprocess / lucid-train / lucid-test  - LUCID original preprocessing + training + test (public model)"
	@echo "  make lucid-detector-image / lucid-lab-test  - live detector image (public model) / offline test on lab recordings"
	@echo "  make exp5a / exp5b  - LUCID live, keep-alive flood: concentrated / distributed (exp5c / exp5d: LOIC-like)"
	@echo "  make lucid-adapted-prep / -train / -test / -image  - ADAPTED LUCID: public + own lab data (same method)"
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
# Exp 5 (LUCID): image + recording of labelled training/test traffic
LUCID_IMAGE := lucid-sidecar:v1
SCEN ?= train
lucid-image:
	docker build -t $(LUCID_IMAGE) sidecar/lucid
	kind load docker-image $(LUCID_IMAGE) --name $(CLUSTER)
exp5-record:
	EVENT_TARGET=$(EVENT_TARGET) ATTACK_X=$(ATTACK_X) ./experiments/ss-lucid-record.sh $(SCEN)
exp5-record-all:
	@for s in train train-blocked test-a test-b; do $(MAKE) exp5-record SCEN=$$s || exit 1; done
# Exp 5: LUCID training data from the PUBLIC datasets of the LUCID paper (t = 10 s, n = 10)
#   data/public/cic-ids2017/Friday-WorkingHours.pcap  (CIC-IDS2017, LOIC HTTP flood)
#   data/public/cse-cic-ids2018/UCAP172.31.69.28 part 1/2  (CSE-CIC-IDS2018 Wed 21 Feb, victim server)
# Runs in the lucid-sidecar image (same tshark as live). Output: data/lucid/*.data
LUCID_DOCKER := docker run --rm -e TZ=UTC -v "$(CURDIR)":/work -w /work $(LUCID_IMAGE)
lucid-image-local:
	docker build -t $(LUCID_IMAGE) sidecar/lucid
lucid-public-2017:
	@mkdir -p data/lucid
	@# the paper uses Friday 15:30-17:00 local time = 18:30-20:00 UTC (the LOIC flood)
	$(LUCID_DOCKER) editcap -A "2017-07-07 18:30:00" -B "2017-07-07 20:00:00" \
	  data/public/cic-ids2017/Friday-WorkingHours.pcap data/lucid/cic2017-fri-1530-1700.pcap
	$(LUCID_DOCKER) python3 -u models/lucid/extract_public.py IDS2017 \
	  data/lucid/10t-10n-IDS2017-preprocess.data data/lucid/cic2017-fri-1530-1700.pcap
lucid-public-2018:
	@mkdir -p data/lucid
	$(LUCID_DOCKER) python3 -u models/lucid/extract_public.py IDS2018 data/lucid/10t-10n-IDS2018-preprocess.data \
	  "data/public/cse-cic-ids2018/UCAP172.31.69.28 part 1" "data/public/cse-cic-ids2018/UCAP172.31.69.28 part 2"

# --- 2018 benign traffic from other machines of the same day (LUCID paper, Sec. IV-B) ---
BENIGN_N ?= 10
BENIGN_DIR := data/public/cse-cic-ids2018/benign
lucid-2018-benign-list:
	python3 models/lucid/fetch_2018_benign.py --n $(BENIGN_N)
lucid-2018-benign-fetch:
	python3 models/lucid/fetch_2018_benign.py --n $(BENIGN_N) --download
lucid-public-2018-benign:
	@mkdir -p data/lucid
	$(LUCID_DOCKER) python3 -u models/lucid/extract_public.py IDS2018 data/lucid/10t-10n-IDS2018benign-preprocess.data \
	  $(sort $(wildcard $(BENIGN_DIR)/pcap/cap*))
# final training folder: IDS2017 + IDS2018 (victim + benign machines), input for LUCID's own preprocessing
lucid-public-train:
	@mkdir -p data/lucid/train
	cp data/lucid/10t-10n-IDS2017-preprocess.data data/lucid/train/
	$(LUCID_DOCKER) python3 -u models/lucid/merge_data.py data/lucid/train/10t-10n-IDS2018-preprocess.data \
	  data/lucid/10t-10n-IDS2018-preprocess.data data/lucid/10t-10n-IDS2018benign-preprocess.data

# --- LUCID's own preprocessing + training on the public data (original code @ 960ef78, unchanged) ---
LUCID_TRAIN_IMAGE := lucid-train:v1
LUCID_TRAIN_RUN := docker run --rm --platform linux/amd64 -e TZ=UTC -v "$(CURDIR)":/work
PREP := data/lucid/prep
LUCID_RUN ?= 10t-10n-public-v1
lucid-train-image:
	docker build --platform linux/amd64 -t $(LUCID_TRAIN_IMAGE) models/lucid
lucid-train-check:
	$(LUCID_TRAIN_RUN) -w /work $(LUCID_TRAIN_IMAGE) python -u models/lucid/train_check.py
# per dataset: balance 50/50, split 90/10 (+10 % of train for validation), normalise; then equal-share mix (UNB201X method)
lucid-preprocess:
	@mkdir -p $(PREP)/IDS2017 $(PREP)/IDS2018 $(PREP)/UNB201X
	$(LUCID_TRAIN_RUN) -w /work $(LUCID_TRAIN_IMAGE) python -u /opt/lucid/lucid_dataset_parser.py \
	  --preprocess_file /work/data/lucid/train/10t-10n-IDS2017-preprocess.data --output_folder /work/$(PREP)/IDS2017
	$(LUCID_TRAIN_RUN) -w /work $(LUCID_TRAIN_IMAGE) python -u /opt/lucid/lucid_dataset_parser.py \
	  --preprocess_file /work/data/lucid/train/10t-10n-IDS2018-preprocess.data --output_folder /work/$(PREP)/IDS2018
	$(LUCID_TRAIN_RUN) -w /work $(LUCID_TRAIN_IMAGE) python -u /opt/lucid/lucid_dataset_parser.py \
	  --balance_folder /work/$(PREP)/IDS2017 /work/$(PREP)/IDS2018 --output_folder /work/$(PREP)/UNB201X
	@ls -l $(PREP)/*/
# grid search (32 combinations) as in lucid_cnn.py; output -> models/lucid/runs/$(LUCID_RUN)/output/
lucid-train:
	@mkdir -p models/lucid/runs/$(LUCID_RUN)
	$(LUCID_TRAIN_RUN) -w /work/models/lucid/runs/$(LUCID_RUN) $(LUCID_TRAIN_IMAGE) python -u /opt/lucid/lucid_cnn.py \
	  --train /work/$(PREP)/UNB201X 2>&1 | tee models/lucid/runs/$(LUCID_RUN)/training-log.txt
# test on the held-out test splits (LUCID's own --predict + our check incl. precision), export weights for the live detector
LUCID_RUN_DIR := models/lucid/runs/$(LUCID_RUN)
LUCID_H5 := $(LUCID_RUN_DIR)/output/10t-10n-IDS201X-LUCID.h5
lucid-test:
	for d in UNB201X IDS2017 IDS2018; do \
	  $(LUCID_TRAIN_RUN) -w /work/$(LUCID_RUN_DIR) $(LUCID_TRAIN_IMAGE) python -u /opt/lucid/lucid_cnn.py \
	    --predict /work/$(PREP)/$$d --model /work/$(LUCID_H5) || exit 1; done
	$(LUCID_TRAIN_RUN) -w /work $(LUCID_TRAIN_IMAGE) python -u models/lucid/export_weights.py $(LUCID_H5) $(LUCID_RUN_DIR)/weights.npz
	$(LUCID_TRAIN_RUN) -w /work $(LUCID_TRAIN_IMAGE) python -u models/lucid/test_public.py $(LUCID_H5) $(LUCID_RUN_DIR)/weights.npz \
	  $(PREP)/UNB201X $(PREP)/IDS2017 $(PREP)/IDS2018 --out $(LUCID_RUN_DIR)/test-results.md
# --- live detector image with the public model + offline test on our lab recordings (Exp 5) ---
LUCID_DETECTOR_IMAGE := lucid-detector:v1
lucid-detector-image:
	@mkdir -p sidecar/lucid/model-public
	cp $(LUCID_RUN_DIR)/weights.npz sidecar/lucid/model-public/weights.npz
	docker build -f sidecar/lucid/Dockerfile.detector -t $(LUCID_DETECTOR_IMAGE) sidecar/lucid
	kind load docker-image $(LUCID_DETECTOR_IMAGE) --name $(CLUSTER)
# newest recording of each test scenario that exists (record with: SNAPLEN=65535 make exp5-record SCEN=test-a)
LAB_SCENS ?= $(foreach s,test-a test-b test-c test-d,$(if $(wildcard experiments/lucid-data/$(s)-*),$(s)))
LAB_TESTS ?= $(foreach s,$(LAB_SCENS),$(lastword $(sort $(wildcard experiments/lucid-data/$(s)-*))))
lucid-lab-test:
	@mkdir -p data/lucid/lab-full
	$(LUCID_TRAIN_RUN) -w /work $(LUCID_TRAIN_IMAGE) python -u models/lucid/build_dataset.py --lucid /opt/lucid \
	  --out data/lucid/lab-full --test $(LAB_TESTS)
	$(LUCID_TRAIN_RUN) -w /work $(LUCID_TRAIN_IMAGE) python -u models/lucid/evaluate.py $(LUCID_H5) $(LUCID_RUN_DIR)/weights.npz \
	  data/lucid/lab-full experiments/lucid-data $(LAB_SCENS) --out $(LUCID_RUN_DIR)/lab-results.md
# Exp 5 LIVE: LUCID sidecar in the gateway pod blocks the IPs it flags (own runner, Exp 1-6 runners unchanged)
# MODEL=public (default) or MODEL=adapted, e.g.  make exp5a MODEL=adapted
MODEL ?= public
# RECHECK=true BLOCK_TTL=60: "block, then check again" variant, e.g.  make exp5b MODEL=adapted RECHECK=true BLOCK_TTL=60
RECHECK ?= false
BLOCK_TTL ?= 30
# ACTION=limit LIMIT_RPS=10: LUCID + rate limiting (listed IPs limited instead of blocked)
# exp5s: legitimate surge (Exp 1 profile), no attack
ACTION ?= block
LIMIT_RPS ?= 10
exp5a exp5b exp5c exp5d exp5s:
	EVENT_TARGET=$(EVENT_TARGET) ATTACK_X=$(ATTACK_X) MODEL=$(MODEL) RECHECK=$(RECHECK) BLOCK_TTL=$(BLOCK_TTL) ACTION=$(ACTION) LIMIT_RPS=$(LIMIT_RPS) ./experiments/ss-run-lucid-experiment.sh $@

# --- ADAPTED LUCID (Exp 5, step 2): same paper method, public data + recordings of OUR cluster ---
# Training recordings (full packets):  SNAPLEN=65535 make exp5-record SCEN=train
#                                      SNAPLEN=65535 make exp5-record SCEN=train-blocked
# The lab data is a third dataset ("IDSLAB") next to IDS2017 / IDS2018: LUCID's own preprocessing
# per dataset, then the equal-share mix (--balance_folder) of all three, then the same grid search.
# Offline tests use the test-a..d recordings, which are never used for training.
ADAPTED_RUN := 10t-10n-adapted-v1
ADAPTED_DIR := models/lucid/runs/$(ADAPTED_RUN)
ADAPTED_H5 := $(ADAPTED_DIR)/output/10t-10n-IDS201X-LUCID.h5
LAB_TRAIN ?= $(lastword $(sort $(wildcard experiments/lucid-data/train-2*))) $(lastword $(sort $(wildcard experiments/lucid-data/train-blocked-*)))
lucid-adapted-prep:
	@test -n "$(strip $(LAB_TRAIN))" || { echo "no training recordings: SNAPLEN=65535 make exp5-record SCEN=train (and train-blocked)"; exit 1; }
	@mkdir -p $(PREP)/IDSLAB $(PREP)/UNB201X-LAB
	$(LUCID_TRAIN_RUN) -w /work $(LUCID_TRAIN_IMAGE) python -u models/lucid/build_dataset.py --lucid /opt/lucid \
	  --out /work/$(PREP)/IDSLAB --id IDSLAB --train $(LAB_TRAIN)
	$(LUCID_TRAIN_RUN) -w /work $(LUCID_TRAIN_IMAGE) python -u /opt/lucid/lucid_dataset_parser.py \
	  --balance_folder /work/$(PREP)/IDS2017 /work/$(PREP)/IDS2018 /work/$(PREP)/IDSLAB --output_folder /work/$(PREP)/UNB201X-LAB
	@ls -l $(PREP)/IDSLAB $(PREP)/UNB201X-LAB
lucid-adapted-train:
	@mkdir -p $(ADAPTED_DIR)
	$(LUCID_TRAIN_RUN) -w /work/$(ADAPTED_DIR) $(LUCID_TRAIN_IMAGE) python -u /opt/lucid/lucid_cnn.py \
	  --train /work/$(PREP)/UNB201X-LAB 2>&1 | tee $(ADAPTED_DIR)/training-log.txt
# held-out test splits (mix, IDS2017, IDS2018, IDSLAB) + export weights + lab recordings test-a..d (never trained on)
lucid-adapted-test:
	for d in UNB201X-LAB IDS2017 IDS2018 IDSLAB; do \
	  $(LUCID_TRAIN_RUN) -w /work/$(ADAPTED_DIR) $(LUCID_TRAIN_IMAGE) python -u /opt/lucid/lucid_cnn.py \
	    --predict /work/$(PREP)/$$d --model /work/$(ADAPTED_H5) || exit 1; done
	$(LUCID_TRAIN_RUN) -w /work $(LUCID_TRAIN_IMAGE) python -u models/lucid/export_weights.py $(ADAPTED_H5) $(ADAPTED_DIR)/weights.npz
	$(LUCID_TRAIN_RUN) -w /work $(LUCID_TRAIN_IMAGE) python -u models/lucid/test_public.py $(ADAPTED_H5) $(ADAPTED_DIR)/weights.npz \
	  $(PREP)/UNB201X-LAB $(PREP)/IDS2017 $(PREP)/IDS2018 $(PREP)/IDSLAB --out $(ADAPTED_DIR)/test-results.md
	$(LUCID_TRAIN_RUN) -w /work $(LUCID_TRAIN_IMAGE) python -u models/lucid/evaluate.py $(ADAPTED_H5) $(ADAPTED_DIR)/weights.npz \
	  data/lucid/lab-full experiments/lucid-data $(LAB_SCENS) --out $(ADAPTED_DIR)/lab-results.md
# live detector image with the adapted model (lucid-detector:v2); v1 (public model) stays as it is
lucid-adapted-image:
	@mkdir -p sidecar/lucid/model-adapted
	cp $(ADAPTED_DIR)/weights.npz sidecar/lucid/model-adapted/weights.npz
	docker build -f sidecar/lucid/Dockerfile.detector --build-arg MODEL_DIR=model-adapted -t lucid-detector:v2 sidecar/lucid
	kind load docker-image lucid-detector:v2 --name $(CLUSTER)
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
