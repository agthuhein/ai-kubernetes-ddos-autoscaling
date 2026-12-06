# AI-Assisted Security-Aware Autoscaling for Kubernetes Microservices Under DDoS Attacks

Master's thesis testbed. It measures how the Kubernetes Horizontal Pod Autoscaler (HPA)
behaves under HTTP-flood DDoS attacks, and whether an AI detector (LUCID, a CNN for
DDoS detection) in front of the HPA reduces unnecessary pods without hurting real users.
It compares this with the standard HPA and with per-IP rate limiting (today's common defence).

**Lab use only:** all attack traffic stays inside the local kind cluster. The k6 attack
scripts refuse any target outside `*.svc.cluster.local`.

## Experiments

All runs use the SeatSurge ticketing app (Spring Boot microservices + MySQL). The HPA
scales `event-service` from 1 to 10 pods, target 200 req/s per pod. In the attack
experiments (Exp 2-5) legit users send 100 req/s for 12 min; the attack starts at 60 s,
ramps to 800 req/s over 3 min and holds for 2 min. Variant **a** = 1 attacker IP
(concentrated flood), **b** = 32 attacker IPs (distributed flood). Exp 1 and Exp 6 have no
attack: legit traffic surges from 100 to 600 req/s. Every experiment was run at least 3 times.

| Exp | What | Command | Results folder |
|---|---|---|---|
| 1 | Baseline: legit traffic only, standard HPA | `make exp1` | `ss-exp1-*` |
| 2 | DDoS attack, standard HPA, no defence | `make exp2` | `ss-exp2-*` |
| 3 | DDoS attack, per-IP rate limiting (30 req/s) | `make exp3a` / `make exp3b` | `ss-exp3a-*` / `ss-exp3b-*` |
| 4 | DDoS attack, LUCID with the public model | `make exp4a` / `make exp4b` | `ss-exp4a-*` / `ss-exp4b-*` |
| 5 | DDoS attack, LUCID with the adapted model (block) | `make exp5a` / `make exp5b` | `ss-exp5a-*` / `ss-exp5b-*` |
|   | ... re-check variant | `make exp5a RECHECK=true BLOCK_TTL=60` | `ss-exp5a-recheck-*` |
|   | ... LUCID + rate limiting variant | `make exp5a ACTION=limit LIMIT_RPS=10` | `ss-exp5a-limit10-*` |
| 6 | Legitimate surge, no attack, LUCID adapted model | `make exp6` | `ss-exp6-*` |

Every run folder in `experiments/results/` has `summary.md` (all numbers), `chart.png`,
`config.txt`, `events.csv`, `replicas.csv` and, for Exp 4-6, `lucid.log` (every decision
of the detector).

- **Public model** (`models/lucid/runs/10t-10n-public-v1`): LUCID trained with the original
  code on the public datasets of the LUCID paper (CIC-IDS2017 + CSE-CIC-IDS2018).
- **Adapted model** (`models/lucid/runs/10t-10n-adapted-v1`): the same method and public data,
  plus labelled recordings of the SeatSurge cluster (`experiments/lucid-data/`).

## Quick start

```bash
make up                     # kind cluster + monitoring + SeatSurge (~10 min)
make exp1                   # one experiment (~15-22 min each)
make lucid-detector-image   # before Exp 4
make lucid-adapted-image    # before Exp 5 and 6
make help                   # all commands
make teardown               # delete the cluster
```

## Repository layout

- `cluster/` – kind cluster setup (1 control plane + nodes for app, legit load, attack load, monitoring)
- `app/` – SeatSurge application (backend services, frontend, gateway, database)
- `k8s/` – app manifests, HPA definitions, monitoring and prometheus-adapter values
- `sidecar/proxy/` – detector proxy (Go) in the gateway pod: labels, blocks or rate-limits requests and exports metrics
- `sidecar/lucid/` – LUCID live detector (packet capture, feature extraction, CNN) and capture image
- `models/lucid/` – LUCID data preparation, training and test scripts, trained models
- `loadgen/` – k6 traffic: legit users and HTTP floods (lab only)
- `experiments/` – one runner per experiment group, results, LUCID recordings
- `analysis/` – charts
- `docs/` – architecture and experiment notes

Large data (public pcaps, LUCID datasets, raw recordings, Prometheus dumps) is not in Git.

## Experiment numbering history

The experiments were renumbered for the thesis on 2026-12-06. Two early simulated-detector
experiments (a "perfect" oracle detector and the same detector with 5/10/20 % random errors)
were dropped from the thesis: the real LUCID detector (Exp 4-6) replaces them. The state
before the renumbering is kept in the Git tag `before-renumber`.

| Now | Before |
|---|---|
| Exp 1, Exp 2 | unchanged |
| Exp 3a / 3b (rate limiting) | Exp 6a / 6b |
| Exp 4a / 4b (public LUCID) | Exp 5a / 5b with `MODEL=public` |
| Exp 5a / 5b (adapted LUCID) | Exp 5a / 5b with `MODEL=adapted` |
| Exp 6 (legit surge) | Exp 5s |
| (dropped) | Exp 3 perfect detector, Exp 4 imperfect detector |
