# =============================================================================
# Thesis lab: Kubernetes HPA under DDoS, on the SeatSurge microservice app.
# Run "make" or "make help" for the list of commands.
# Lab use only: all attack traffic stays inside the local kind cluster.
# =============================================================================
CLUSTER := ai-ddos-lab
export KUBECONFIG ?= $(HOME)/.kube/config

# --- Google Cloud (GKE) ----------------------------------------------------------
# The same experiment commands run on GKE when kubectl points to a GKE cluster
# (context "gke_<project>_<zone>_<cluster>", set by "make gke-up"): our images
# then come from Artifact Registry and result folders get the suffix "-gke".
# With the kind context nothing changes.
GKE_REGION ?= europe-west4
GKE_ZONE ?= europe-west4-a
GKE_CLUSTER ?= ai-ddos-gke
KCTX := $(shell kubectl config current-context 2>/dev/null)
ifneq ($(filter gke_%,$(KCTX)),)
GKE_PROJECT ?= $(word 2,$(subst _, ,$(KCTX)))
export IMAGE_PREFIX := $(GKE_REGION)-docker.pkg.dev/$(GKE_PROJECT)/thesis/
export RESULT_SUFFIX := -gke
endif

# HPA target for event-service (req/s per pod), from calibration with the
# full traffic mix:  PROFILE=users make calibrate  -> "suggested HPA target"
EVENT_TARGET ?= 200
# Exp 2-5: attack peak = ATTACK_X * EVENT_TARGET req/s (HTTP flood, lab only)
ATTACK_X ?= 4
# Exp 3: per-IP rate limit (req/s per client IP)
LIMIT ?= 30
# Calibration: which service
SVC ?= event

.PHONY: help up lab teardown verify status grafana prometheus forward \
        build deploy test down proxy-build adapter-reload metric-check \
        calibrate watch exp1 exp2 exp3a exp3b exp4a exp4b exp5a exp5b exp6 \
        results diagnose loadgen-clean \
        lucid-image lucid-record lucid-record-all \
        lucid-image-local lucid-public-2017 lucid-public-2018 \
        lucid-2018-benign-list lucid-2018-benign-fetch lucid-public-2018-benign lucid-public-train \
        lucid-train-image lucid-train-check lucid-preprocess lucid-train lucid-test \
        lucid-detector-image lucid-lab-test \
        lucid-adapted-prep lucid-adapted-train lucid-adapted-test lucid-adapted-image \
        lucid-bias-audit lucid-clean-prep lucid-clean-train lucid-clean-test lucid-clean-image lucid-clean-audit \
        gke-up gke-images gke-deploy gke-down gke-status where

help:
	@echo "DAILY"
	@echo "  make up          - everything from zero: cluster + monitoring + SeatSurge + test (~10 min)"
	@echo "  make teardown    - delete the cluster (end of the day)"
	@echo ""
	@echo "EXPERIMENTS (EVENT_TARGET=$(EVENT_TARGET) req/s per pod; a = 1 attacker IP, b = 32 attacker IPs)"
	@echo "  make watch       - live view of the HPA + pods (2nd terminal)"
	@echo "  make exp1        - Exp 1 baseline: legit traffic only, standard HPA (~15 min)"
	@echo "  make exp2        - Exp 2 standard HPA under attack, no defence (~22 min)"
	@echo "  make exp3a / exp3b  - Exp 3 per-IP rate limiting (LIMIT=$(LIMIT))"
	@echo "  make exp4a / exp4b  - Exp 4 LUCID, public model (needs: make lucid-detector-image)"
	@echo "  make exp5a / exp5b  - Exp 5 LUCID, adapted model (needs: make lucid-adapted-image)"
	@echo "                        variants: RECHECK=true BLOCK_TTL=60  |  ACTION=limit LIMIT_RPS=10"
	@echo "  make exp6        - Exp 6 legitimate surge, no attack, LUCID adapted model"
	@echo ""
	@echo "LUCID MODEL (data + training)"
	@echo "  make lucid-image - LUCID capture image (recording + feature extraction) into kind"
	@echo "  make lucid-record SCEN=train|train-blocked|test-a|test-b|test-c|test-d  - record labelled lab traffic (~10 min)"
	@echo "  make lucid-record-all  - train, train-blocked, test-a, test-b (~40 min)"
	@echo "  make lucid-image-local / lucid-public-2017 / lucid-public-2018  - LUCID training data (public datasets)"
	@echo "  make lucid-2018-benign-list / -fetch / lucid-public-2018-benign / lucid-public-train  - 2018 benign machines + final training folder"
	@echo "  make lucid-train-image / lucid-train-check / lucid-preprocess / lucid-train / lucid-test  - LUCID original preprocessing + training + test (public model)"
	@echo "  make lucid-detector-image / lucid-lab-test  - live detector image (public model, Exp 4) / offline test on lab recordings"
	@echo "  make lucid-adapted-prep / -train / -test / -image  - ADAPTED LUCID (Exp 5, 6): public + own lab data (same method)"
	@echo "  make lucid-bias-audit  - bias audit of the public + adapted model (features, data, model reliance)"
	@echo "  make lucid-record SCEN=train-clean / SCEN=train-surge  - CLEAN training data (bias-audited)"
	@echo "  make lucid-clean-prep / -train / -test / -image / -audit  - CLEAN adapted LUCID; run with LUCID_MODEL=clean"
	@echo "                        e.g. make exp5a LUCID_MODEL=clean  /  make exp6 LUCID_MODEL=clean"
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
	@echo "GOOGLE CLOUD (GKE, costs money while the cluster exists - always end with make gke-down)"
	@echo "  make gke-up      - GKE cluster + monitoring + images + SeatSurge + test (~20 min)"
	@echo "  make gke-down    - delete the GKE cluster (end of every cloud session)"
	@echo "  make gke-status / make where  - GKE nodes / which cluster kubectl talks to"
	@echo "  then the same commands: make exp1, exp2, exp3a/b, exp4a, exp5a/b, exp6  -> results ss-*-gke-*"
	@echo "  back to kind: make up (or: kubectl config use-context kind-$(CLUSTER))"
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
# Each group of experiments has its own runner.
# Exp 1: legit traffic only, standard HPA
exp1:
	EVENT_TARGET=$(EVENT_TARGET) ./experiments/ss-run-experiment.sh exp1
# Exp 2: standard HPA under attack, no defence
exp2:
	EVENT_TARGET=$(EVENT_TARGET) ATTACK_X=$(ATTACK_X) ./experiments/ss-run-attack-experiment.sh exp2
# Exp 3: per-IP rate limiting (a = 1 attacker IP, b = 32 attacker IPs)
exp3a exp3b:
	EVENT_TARGET=$(EVENT_TARGET) ATTACK_X=$(ATTACK_X) LIMIT=$(LIMIT) ./experiments/ss-run-ratelimit-experiment.sh $@
# Exp 4-6: LUCID live in the gateway pod (Exp 4 public model, Exp 5 adapted model, Exp 6 legit surge)
# Exp 5 variants: RECHECK=true BLOCK_TTL=60 ("block, then check again"),
#                 ACTION=limit LIMIT_RPS=10 (LUCID + rate limiting: listed IPs limited instead of blocked)
RECHECK ?= false
BLOCK_TTL ?= 30
ACTION ?= block
LIMIT_RPS ?= 10
# LUCID_MODEL=clean (Exp 5, 6): the clean adapted model from the bias audit (lucid-detector:v3)
LUCID_MODEL ?= adapted
exp4a exp4b exp5a exp5b exp6:
	EVENT_TARGET=$(EVENT_TARGET) ATTACK_X=$(ATTACK_X) LUCID_MODEL=$(LUCID_MODEL) RECHECK=$(RECHECK) BLOCK_TTL=$(BLOCK_TTL) ACTION=$(ACTION) LIMIT_RPS=$(LIMIT_RPS) ./experiments/ss-run-lucid-experiment.sh $@

# --- LUCID: capture image + recording of labelled training/test traffic ----------
LUCID_IMAGE := lucid-sidecar:v1
SCEN ?= train
lucid-image:
	docker build -t $(LUCID_IMAGE) sidecar/lucid
	kind load docker-image $(LUCID_IMAGE) --name $(CLUSTER)
lucid-record:
	EVENT_TARGET=$(EVENT_TARGET) ATTACK_X=$(ATTACK_X) ./experiments/ss-lucid-record.sh $(SCEN)
lucid-record-all:
	@for s in train train-blocked test-a test-b; do $(MAKE) lucid-record SCEN=$$s || exit 1; done
# LUCID training data from the PUBLIC datasets of the LUCID paper (t = 10 s, n = 10)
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
# --- live detector image with the public model (Exp 4) + offline test on our lab recordings ---
LUCID_DETECTOR_IMAGE := lucid-detector:v1
lucid-detector-image:
	@mkdir -p sidecar/lucid/model-public
	cp $(LUCID_RUN_DIR)/weights.npz sidecar/lucid/model-public/weights.npz
	docker build -f sidecar/lucid/Dockerfile.detector -t $(LUCID_DETECTOR_IMAGE) sidecar/lucid
	kind load docker-image $(LUCID_DETECTOR_IMAGE) --name $(CLUSTER)
# newest recording of each test scenario that exists (record with: SNAPLEN=65535 make lucid-record SCEN=test-a)
LAB_SCENS ?= $(foreach s,test-a test-b test-c test-d,$(if $(wildcard experiments/lucid-data/$(s)-*),$(s)))
LAB_TESTS ?= $(foreach s,$(LAB_SCENS),$(lastword $(sort $(wildcard experiments/lucid-data/$(s)-*))))
lucid-lab-test:
	@mkdir -p data/lucid/lab-full
	$(LUCID_TRAIN_RUN) -w /work $(LUCID_TRAIN_IMAGE) python -u models/lucid/build_dataset.py --lucid /opt/lucid \
	  --out data/lucid/lab-full --test $(LAB_TESTS)
	$(LUCID_TRAIN_RUN) -w /work $(LUCID_TRAIN_IMAGE) python -u models/lucid/evaluate.py $(LUCID_H5) $(LUCID_RUN_DIR)/weights.npz \
	  data/lucid/lab-full experiments/lucid-data $(LAB_SCENS) --out $(LUCID_RUN_DIR)/lab-results.md

# --- ADAPTED LUCID (Exp 5, 6): same paper method, public data + recordings of OUR cluster ---
# Training recordings (full packets):  SNAPLEN=65535 make lucid-record SCEN=train
#                                      SNAPLEN=65535 make lucid-record SCEN=train-blocked
# The lab data is a third dataset ("IDSLAB") next to IDS2017 / IDS2018: LUCID's own preprocessing
# per dataset, then the equal-share mix (--balance_folder) of all three, then the same grid search.
# Offline tests use the test-a..d recordings, which are never used for training.
ADAPTED_RUN := 10t-10n-adapted-v1
ADAPTED_DIR := models/lucid/runs/$(ADAPTED_RUN)
ADAPTED_H5 := $(ADAPTED_DIR)/output/10t-10n-IDS201X-LUCID.h5
LAB_TRAIN ?= $(lastword $(sort $(wildcard experiments/lucid-data/train-2*))) $(lastword $(sort $(wildcard experiments/lucid-data/train-blocked-*)))
lucid-adapted-prep:
	@test -n "$(strip $(LAB_TRAIN))" || { echo "no training recordings: SNAPLEN=65535 make lucid-record SCEN=train (and train-blocked)"; exit 1; }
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

# --- BIAS AUDIT + CLEAN adapted LUCID (6 Dec 2026) -------------------------------------
# Audit: which features reveal the environment, which carry the label, what the models rely on.
lucid-bias-audit:
	$(LUCID_TRAIN_RUN) -w /work $(LUCID_TRAIN_IMAGE) python -u models/lucid/bias_audit.py --root data/lucid --lab IDSLAB \
	  --model public=$(LUCID_RUN_DIR)/weights.npz --model adapted=$(ADAPTED_DIR)/weights.npz \
	  --out $(ADAPTED_DIR)/bias-audit.md
# Clean model: same LUCID method and 11 features, cleaned lab data:
#   no train-blocked (403 answers labelled "attack"), + legit surge, attack with the legit request mix.
# Recordings (full packets):  SNAPLEN=65535 make lucid-record SCEN=train-clean
#                             SNAPLEN=65535 make lucid-record SCEN=train-surge
CLEAN_RUN := 10t-10n-clean-v1
CLEAN_DIR := models/lucid/runs/$(CLEAN_RUN)
CLEAN_H5 := $(CLEAN_DIR)/output/10t-10n-IDS201X-LUCID.h5
CLEAN_TRAIN ?= $(lastword $(sort $(wildcard experiments/lucid-data/train-clean-*))) $(lastword $(sort $(wildcard experiments/lucid-data/train-surge-*)))
lucid-clean-prep:
	@test $(words $(CLEAN_TRAIN)) -eq 2 || { echo "need both recordings: SNAPLEN=65535 make lucid-record SCEN=train-clean  and  SCEN=train-surge"; exit 1; }
	@mkdir -p $(PREP)/IDSCLEAN $(PREP)/UNB201X-CLEAN
	$(LUCID_TRAIN_RUN) -w /work $(LUCID_TRAIN_IMAGE) python -u models/lucid/build_dataset.py --lucid /opt/lucid \
	  --out /work/$(PREP)/IDSCLEAN --id IDSCLEAN --train $(CLEAN_TRAIN)
	$(LUCID_TRAIN_RUN) -w /work $(LUCID_TRAIN_IMAGE) python -u /opt/lucid/lucid_dataset_parser.py \
	  --balance_folder /work/$(PREP)/IDS2017 /work/$(PREP)/IDS2018 /work/$(PREP)/IDSCLEAN --output_folder /work/$(PREP)/UNB201X-CLEAN
	@ls -l $(PREP)/IDSCLEAN $(PREP)/UNB201X-CLEAN
lucid-clean-train:
	@mkdir -p $(CLEAN_DIR)
	$(LUCID_TRAIN_RUN) -w /work/$(CLEAN_DIR) $(LUCID_TRAIN_IMAGE) python -u /opt/lucid/lucid_cnn.py \
	  --train /work/$(PREP)/UNB201X-CLEAN 2>&1 | tee $(CLEAN_DIR)/training-log.txt
lucid-clean-test:
	for d in UNB201X-CLEAN IDS2017 IDS2018 IDSCLEAN; do \
	  $(LUCID_TRAIN_RUN) -w /work/$(CLEAN_DIR) $(LUCID_TRAIN_IMAGE) python -u /opt/lucid/lucid_cnn.py \
	    --predict /work/$(PREP)/$$d --model /work/$(CLEAN_H5) || exit 1; done
	$(LUCID_TRAIN_RUN) -w /work $(LUCID_TRAIN_IMAGE) python -u models/lucid/export_weights.py $(CLEAN_H5) $(CLEAN_DIR)/weights.npz
	$(LUCID_TRAIN_RUN) -w /work $(LUCID_TRAIN_IMAGE) python -u models/lucid/test_public.py $(CLEAN_H5) $(CLEAN_DIR)/weights.npz \
	  $(PREP)/UNB201X-CLEAN $(PREP)/IDS2017 $(PREP)/IDS2018 $(PREP)/IDSCLEAN --out $(CLEAN_DIR)/test-results.md
	$(LUCID_TRAIN_RUN) -w /work $(LUCID_TRAIN_IMAGE) python -u models/lucid/evaluate.py $(CLEAN_H5) $(CLEAN_DIR)/weights.npz \
	  data/lucid/lab-full experiments/lucid-data $(LAB_SCENS) --out $(CLEAN_DIR)/lab-results.md
lucid-clean-audit:
	$(LUCID_TRAIN_RUN) -w /work $(LUCID_TRAIN_IMAGE) python -u models/lucid/bias_audit.py --root data/lucid --lab IDSCLEAN \
	  --model adapted=$(ADAPTED_DIR)/weights.npz --model clean=$(CLEAN_DIR)/weights.npz \
	  --out $(CLEAN_DIR)/bias-audit.md
# live detector image with the clean model (lucid-detector:v3); v1 and v2 stay as they are
lucid-clean-image:
	@mkdir -p sidecar/lucid/model-clean
	cp $(CLEAN_DIR)/weights.npz sidecar/lucid/model-clean/weights.npz
	docker build -f sidecar/lucid/Dockerfile.detector --build-arg MODEL_DIR=model-clean -t lucid-detector:v3 sidecar/lucid
	kind load docker-image lucid-detector:v3 --name $(CLUSTER)

# --- LUCID cloud model (10t-10n-cloud-v1): SAME method as the adapted model, but the
# own recordings come from GKE (experiments/lucid-data-gke/train-* and train-blocked-*).
# Record on GKE: SNAPLEN=65535 make lucid-record SCEN=train / SCEN=train-blocked
CLOUD_RUN := 10t-10n-cloud-v1
CLOUD_DIR := models/lucid/runs/$(CLOUD_RUN)
CLOUD_H5 := $(CLOUD_DIR)/output/10t-10n-IDS201X-LUCID.h5
CLOUD_TRAIN ?= $(lastword $(sort $(wildcard experiments/lucid-data-gke/train-2*))) $(lastword $(sort $(wildcard experiments/lucid-data-gke/train-blocked-*)))
lucid-cloud-prep:
	@test $(words $(CLOUD_TRAIN)) -eq 2 || { echo "need both GKE recordings: SNAPLEN=65535 make lucid-record SCEN=train  and  SCEN=train-blocked (on GKE)"; exit 1; }
	@mkdir -p $(PREP)/IDSGKE $(PREP)/UNB201X-GKE
	$(LUCID_TRAIN_RUN) -w /work $(LUCID_TRAIN_IMAGE) python -u models/lucid/build_dataset.py --lucid /opt/lucid \
	  --out /work/$(PREP)/IDSGKE --id IDSGKE --train $(CLOUD_TRAIN)
	$(LUCID_TRAIN_RUN) -w /work $(LUCID_TRAIN_IMAGE) python -u /opt/lucid/lucid_dataset_parser.py \
	  --balance_folder /work/$(PREP)/IDS2017 /work/$(PREP)/IDS2018 /work/$(PREP)/IDSGKE --output_folder /work/$(PREP)/UNB201X-GKE
	@ls -l $(PREP)/IDSGKE $(PREP)/UNB201X-GKE
lucid-cloud-train:
	@mkdir -p $(CLOUD_DIR)
	$(LUCID_TRAIN_RUN) -w /work/$(CLOUD_DIR) $(LUCID_TRAIN_IMAGE) python -u /opt/lucid/lucid_cnn.py \
	  --train /work/$(PREP)/UNB201X-GKE 2>&1 | tee $(CLOUD_DIR)/training-log.txt
lucid-cloud-test:
	for d in UNB201X-GKE IDS2017 IDS2018 IDSGKE IDSLAB; do \
	  $(LUCID_TRAIN_RUN) -w /work/$(CLOUD_DIR) $(LUCID_TRAIN_IMAGE) python -u /opt/lucid/lucid_cnn.py \
	    --predict /work/$(PREP)/$$d --model /work/$(CLOUD_H5) || exit 1; done
	$(LUCID_TRAIN_RUN) -w /work $(LUCID_TRAIN_IMAGE) python -u models/lucid/export_weights.py $(CLOUD_H5) $(CLOUD_DIR)/weights.npz
	$(LUCID_TRAIN_RUN) -w /work $(LUCID_TRAIN_IMAGE) python -u models/lucid/test_public.py $(CLOUD_H5) $(CLOUD_DIR)/weights.npz \
	  $(PREP)/UNB201X-GKE $(PREP)/IDS2017 $(PREP)/IDS2018 $(PREP)/IDSGKE $(PREP)/IDSLAB --out $(CLOUD_DIR)/test-results.md
# copies the weights for the v4 image; build + push it with: make gke-images
lucid-cloud-image:
	@mkdir -p sidecar/lucid/model-cloud
	cp $(CLOUD_DIR)/weights.npz sidecar/lucid/model-cloud/weights.npz
	@echo "weights in sidecar/lucid/model-cloud - now run: make gke-images  (pushes lucid-detector:v4)"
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

# --- Google Cloud (GKE) ------------------------------------------------------------
GKE_ENV = GKE_REGION=$(GKE_REGION) GKE_ZONE=$(GKE_ZONE) GKE_CLUSTER=$(GKE_CLUSTER)
gke-up:
	$(GKE_ENV) ./cluster/gke-setup.sh
	$(GKE_ENV) ./cluster/gke-images.sh
	$(MAKE) gke-deploy
gke-images:
	$(GKE_ENV) ./cluster/gke-images.sh
gke-deploy:
	@case "$$(kubectl config current-context)" in gke_*) ;; *) echo "kubectl is not on a GKE cluster - run make gke-up"; exit 1;; esac
	IMAGE_PREFIX=$(GKE_REGION)-docker.pkg.dev/$$(gcloud config get-value project 2>/dev/null)/thesis/ ./app/scripts/seatsurge.sh deploy
	@# Cloud calibration (6 Dec 2026): at 2 vCPU MySQL was the bottleneck on GKE (CPU at its
	@# limit in Exp 1; a cloud vCPU is much slower than an M3 core) -> 4 vCPU in the cloud.
	kubectl -n seatsurge set resources statefulset/mysql -c mysql --requests=cpu=1,memory=512Mi --limits=cpu=4,memory=1Gi
	kubectl -n seatsurge rollout status statefulset/mysql --timeout=300s
	sleep 20
	./app/scripts/seatsurge.sh test
gke-down:
	$(GKE_ENV) ./cluster/gke-teardown.sh
gke-status:
	gcloud container clusters list
	kubectl get nodes -L testbed/role,node.kubernetes.io/instance-type
where:
	@echo "kubectl context: $(KCTX)"
	@echo "image prefix:    $(if $(IMAGE_PREFIX),$(IMAGE_PREFIX),(kind: local images))"
	@echo "result suffix:   $(if $(RESULT_SUFFIX),$(RESULT_SUFFIX),(none: local results))"
