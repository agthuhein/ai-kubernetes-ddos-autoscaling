# AI-Assisted Security-Aware Autoscaling for Kubernetes Microservices Under DDoS Attacks

Code, configuration and measured results for my MEng thesis (Computer Science, GISMA University of Applied Sciences, December 2026).

> **Question.** The Kubernetes Horizontal Pod Autoscaler (HPA) cannot tell an attack from real demand. Under an HTTP flood it adds pods for the attacker, so the operator pays for the attack and real users can still be slowed down.
> Can an AI DDoS detector in front of the HPA make it scale only for real users? How does it compare with per-IP rate limiting, today's common defence?

The testbed runs the same experiments in two places:
- **locally:** a kind cluster on a MacBook Pro M3 Pro
- **in the cloud:** Google Kubernetes Engine (GKE)

The AI detector is **LUCID**, a lightweight CNN for DDoS detection ([Doriguzzi-Corin et al., 2020](https://doi.org/10.1109/TNSM.2020.2971776)). It was integrated as a live sidecar and trained in four versions: public, adapted, clean and cloud.

> **Lab use only.** All attack traffic stays inside the cluster. The k6 attack scripts refuse any target outside `*.svc.cluster.local`.

---

## Key findings

| # | Finding |
|---|---|
| 1 | **The plain HPA pays for the attacker.** A 1-IP flood takes `event-service` from 1 to about 5 pods (≈ 2.7× the pod-minutes that real users need). Users still suffer, because the shared MySQL database is the bottleneck. |
| 2 | **Rate limiting depends on the shape of the attack.** At 30 req/s per IP it stops 94.7 % of a 1-IP flood (1 pod, no users hurt). It stops 0 % of a 32-IP flood where each bot stays under the limit. |
| 3 | **Off-the-shelf AI does not transfer.** LUCID trained on the public datasets (CIC-IDS2017 / CSE-CIC-IDS2018) stops 0 % of the attack in our cluster, because our traffic differs from that data (dataset shift). |
| 4 | **Adapted AI works, but only in the environment it learned.** Trained with laptop recordings, LUCID stops 100 % of the 1-IP flood on the laptop (1 pod, 0 % users hurt). The same model stops only 21 % in GKE. Retraining on GKE traffic brings it back to 99.8 %. |
| 5 | **The distributed flood stays an open problem.** When each attacker IP sends about as much as a real user, neither rate limiting nor any LUCID version separates them reliably (cloud model: 15.8 % stopped). |
| 6 | **AI can be wrong about real surges.** The adapted model blocked 78 % of a legitimate surge in 1 of 3 local runs. The bias-audited "clean" model blocked it in all three. |

All numbers are means of 3 runs. Full tables: [`docs/results.md`](docs/results.md).

---

## Architecture

```mermaid
flowchart LR
  L[k6 legit users<br/>legit-load node] --> P
  A[k6 HTTP flood<br/>attack-load node] --> P
  subgraph GW[gateway pod]
    P[detector proxy - Go<br/>count / block / rate-limit] --> N[Nginx]
    S[LUCID sidecar<br/>capture → 11 features → CNN] -- attacker IPs --> P
  end
  N --> E[event-service<br/>HPA 1–10 pods]
  N --> U[user-service]
  N --> B[booking-service]
  E & U & B --> DB[(MySQL)]
  P -- metrics per verdict --> PR[Prometheus]
  PR --> AD[prometheus-adapter] -- external metric --> H[HPA]
  H -. scales .-> E
```

- **SeatSurge**, a ticket-sales app written for this thesis:
  - `event-service` and `booking-service` in Java / Spring Boot
  - `user-service` in Node.js
  - MySQL with one schema per service
- **The detector proxy** sits in the gateway pod. It labels every request and exports `proxy_requests_total{verdict=…}`.
- **The HPA scales on request rate, not CPU.** prometheus-adapter turns that count into an external metric (target **200 req/s per pod**, from calibration). The defences change only *which* requests the metric counts:

| Metric | Counts | Used in |
|---|---|---|
| `seatsurge_total_requests_per_second` | every request (naive HPA) | Exp 1, 2 |
| `seatsurge_passed_requests_per_second` | requests not rate-limited (no HTTP 429) | Exp 3 |
| `seatsurge_legit_requests_per_second` | requests LUCID does not block | Exp 4–6 |

More detail: [`docs/seatsurge-architecture-and-api.md`](docs/seatsurge-architecture-and-api.md) and [`docs/step3-autoscaling.md`](docs/step3-autoscaling.md).

---

## Experiments

**Traffic in the attack runs (Exp 2–5).**
- Real users send 100 req/s for 12 min, from 5 legit IPs.
- The HTTP flood starts at 60 s, ramps to 800 req/s over 3 min, then holds for 2 min.
- **a** = 1 attacker IP (concentrated). **b** = 32 attacker IPs × 25 req/s (distributed).

**Traffic in Exp 1 and Exp 6.** No attack. Real traffic surges from 100 to 600 req/s.

Every experiment was run 3 times, locally and on GKE, with success criteria fixed before the runs.

| Exp | Defence | Local | GKE | Results folder |
|---|---|---|---|---|
| 1 | none: baseline, real surge | `make exp1` | same | `ss-exp1-*` |
| 2 | none: plain HPA under attack | `make exp2` | same | `ss-exp2-*` |
| 3 | per-IP rate limiting, 30 req/s | `make exp3a` / `exp3b` | same | `ss-exp3a-*` / `ss-exp3b-*` |
| 4 | LUCID, public model | `make exp4a` / `exp4b` | `exp4a` | `ss-exp4a-*` / `ss-exp4b-*` |
| 5 | LUCID, adapted model (laptop data) | `make exp5a` / `exp5b` | same | `ss-exp5a-*` / `ss-exp5b-*` |
|   | … re-check variant | `make exp5a RECHECK=true BLOCK_TTL=60` | – | `ss-exp5a-recheck-*` |
|   | … LUCID + rate limit variant | `make exp5a ACTION=limit LIMIT_RPS=10` | – | `ss-exp5a-limit10-*` |
|   | … clean (bias-audited) model | `make exp5a LUCID_MODEL=clean` | – | `ss-exp5a-clean-*` |
|   | … cloud model (GKE data) | – | `make exp5a LUCID_MODEL=cloud` | `ss-exp5a-cloudmodel-gke-*` |
| 6 | LUCID, adapted model, real surge (false-alarm test) | `make exp6` | same | `ss-exp6-*` |

GKE result folders end in `-gke-<timestamp>`.

Each run folder in [`experiments/results/`](experiments/results) contains:
- `summary.md`: all numbers
- `chart.png`
- `config.txt`
- `events.csv` and `replicas.csv`
- `lucid.log`, for the LUCID runs only: every decision of the detector

Folders whose names end in `-INVALID-…` are kept for transparency and are not used in the thesis.

---

## LUCID models

| Model | Trained on | Folder |
|---|---|---|
| public | CIC-IDS2017 + CSE-CIC-IDS2018 (the paper's data) | `models/lucid/runs/10t-10n-public-v1` |
| adapted | public data + labelled laptop recordings | `models/lucid/runs/10t-10n-adapted-v1` |
| clean | adapted, after a bias audit of the recordings | `models/lucid/runs/10t-10n-clean-v1` |
| cloud | public data + labelled GKE recordings | `models/lucid/runs/10t-10n-cloud-v1` |

All models use the same method: LUCID's original code, t = 10 s windows, n = 10 packets per flow, 11 features.

Each folder has the training log, offline test results (`test-results.md`), live lab results and the bias audit, where one was done. The weights (`weights.npz`, ~50 KB) run in the sidecar with numpy.

Details: [`docs/lucid-models.md`](docs/lucid-models.md).

---

## Quick start

**Local requirements:** Docker Desktop (≥ 10 CPUs, 11 GB), kind, kubectl, helm, Python 3 with matplotlib.

```bash
make up                     # kind cluster + monitoring + SeatSurge (~10 min)
make exp1                   # one experiment (~15–22 min)
make lucid-detector-image   # before Exp 4
make lucid-adapted-image    # before Exp 5 and 6
make help                   # all commands
make teardown               # delete the cluster
```

**On Google Cloud.** This costs money while the cluster exists, so always finish with `make gke-down`.

```bash
gcloud config set project <your-project>
make gke-up                 # GKE cluster + images + monitoring + SeatSurge (~20 min)
make exp1                   # the same commands; results get the suffix -gke
make gke-down               # delete the cluster
```

Step-by-step guide, including LUCID training: [`docs/reproduce.md`](docs/reproduce.md).

---

## Repository layout

```
app/            SeatSurge: backend services, DB schemas, gateway config, deploy script
cluster/        kind and GKE setup / teardown, testbed checks, recorded tool versions
k8s/            manifests: app, HPAs, defences, monitoring, prometheus-adapter
sidecar/proxy/  detector proxy (Go): label, block or rate-limit; Prometheus metrics
sidecar/lucid/  LUCID live detector (capture, feature extraction, CNN) + model weights
models/lucid/   dataset building, training, testing, bias audit, trained models
loadgen/        k6 scripts: legit users and HTTP floods (lab only)
experiments/    one runner per experiment group, results, LUCID recordings
analysis/       chart drawing
docs/           architecture, experiment plan, results, reproduction guide
```

The repository does not contain:
- the large public pcaps
- the prepared LUCID datasets (`data/`)
- raw k6 logs and Prometheus dumps
- secrets: database passwords and the JWT secret are generated inside the cluster

## Tested versions

- **Local:** kind 0.33, Kubernetes 1.37, kube-prometheus-stack 92.3, prometheus-adapter 5.3 ([`cluster/versions.txt`](cluster/versions.txt))
- **GKE:** Kubernetes 1.36 in europe-west4-a. App node e2-standard-16; load and monitoring nodes e2-standard-4 ([`cluster/versions-gke.txt`](cluster/versions-gke.txt))

## Experiment numbering

The experiments were renumbered for the thesis on 6 December 2026. Two early experiments with simulated detectors were dropped: a "perfect" oracle, and the oracle with 5/10/20 % random errors. Their code and results are kept in the Git tag `before-renumber`. See [`docs/experiment-plan.md`](docs/experiment-plan.md).

## Author

Aung Thu Hein. Supervisor: Mr. Saeed Zahedi. GISMA University of Applied Sciences.
