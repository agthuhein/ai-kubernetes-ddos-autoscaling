# LUCID in this testbed

LUCID (*Lightweight, Usable CNN in DDoS Detection*, [Doriguzzi-Corin et al., 2020](https://doi.org/10.1109/TNSM.2020.2971776)) classifies short packet sequences per flow as DDoS or benign. We use its original code ([doriguzzi/lucid-ddos](https://github.com/doriguzzi/lucid-ddos)) for data preparation and training. Our own code covers live use, data recording, testing and the bias audit.

## How it runs live

```
gateway pod
 ├─ detector proxy (Go)  ◄── attacker IP list ──┐
 └─ LUCID sidecar                               │
     tshark ring capture → flows (t = 10 s, n = 10 packets, 11 features)
       → CNN (numpy, ~2,200 parameters) → per-IP majority vote → block list
```

**Features.** The 11 features per packet are:
- time offset
- packet length
- highest layer
- IP flags
- protocols
- TCP length, ack, flags and window
- UDP length
- ICMP type

**Decision.** An IP is flagged when most of its flows in a window score ≥ 0.5.

**Actions.** The proxy blocks a flagged IP (HTTP 403) or limits it (`ACTION=limit`, HTTP 429) for `BLOCK_TTL` seconds (default 30).

**HPA input.** The HPA counts only requests the proxy does not block (`seatsurge_legit_requests_per_second`).

**Same features in training and live.** The live feature extractor (`sidecar/lucid/lucid_features.py`) was checked against LUCID's own parser and produces identical features (`models/lucid/check_features.py`). The numpy forward pass gives the same scores as TensorFlow (largest difference ≈ 2e-6; see the `numpy = TF` column in each `test-results.md`).

## The four models

| Model | Training data | Image | Used in |
|---|---|---|---|
| `10t-10n-public-v1` | CIC-IDS2017 (Fri, HTTP DDoS / LOIC) + CSE-CIC-IDS2018 (Wed, HTTP DDoS / HOIC) + benign, balanced | `lucid-detector:v1` | Exp 4 |
| `10t-10n-adapted-v1` | public data + laptop recordings `train` and `train-blocked` | `lucid-detector:v2` | Exp 5, Exp 6 |
| `10t-10n-clean-v1` | public data + laptop recordings `train-clean` and `train-surge`: new recordings made after the bias audit, with no blocked-client recording | `lucid-detector:v3` | Exp 5/6 `LUCID_MODEL=clean` |
| `10t-10n-cloud-v1` | public data + GKE recordings `train` and `train-blocked` | `lucid-detector:v4` | Exp 5 on GKE `LUCID_MODEL=cloud` |

`10t-10n-lab-v1` is an early test model trained only on lab traffic. It was not used in the thesis.

**Recordings.** The own recordings are in `experiments/lucid-data/` (laptop) and `experiments/lucid-data-gke/` (cloud). Each recording folder holds its config and summary; the pcaps are not in Git.

**Labels.** Each packet is labelled by its source IP range. Legit and attack k6 pods run on separate nodes, so their pod IP ranges never overlap. The ranges are used only for labelling and for counting mistakes, never as a feature.

## Bias audit

The supervisor asked whether the model only recognises *who* sends, not *what* is sent. `models/lucid/bias_audit.py` checks this on the prepared data:
- **Identity:** the features carry no IP, port or identity information.
- **Single features:** it tests each feature alone with a one-feature classifier.
- **Shortcuts in the recordings:** it tests the training recordings for shortcuts.

Results are in `bias-audit.md` in the adapted and clean model folders.

**Two shortcuts were found in the adapted model's data:**
1. **Content.** Attack and legit requests differed in content and size.
2. **Self-confirming block.** The `train-blocked` recording teaches that a client getting fast 403 answers is an attacker. Live, a wrongly blocked user is then kept blocked.

**The clean model removes both.** It did better offline: legit windows wrongly flagged fell from 35.9 % to 4.9 %. Live it did worse (see [`results.md`](results.md)). Without the shortcuts, per-connection rate and timing is the main signal left, and a busy legit client then looks like a flood.

## Training commands

```bash
make lucid-train-image          # Docker image with LUCID's code (TensorFlow, CPU)
make lucid-public-2017 lucid-public-2018   # extract the public pcaps (data/, not in Git)
make lucid-preprocess lucid-train lucid-test          # public model
SNAPLEN=65535 make lucid-record SCEN=train   # record own labelled traffic (also train-blocked, train-clean, train-surge, test-a ... test-d)
make lucid-adapted-prep lucid-adapted-train lucid-adapted-test lucid-adapted-image
make lucid-bias-audit
make lucid-clean-prep lucid-clean-train lucid-clean-test lucid-clean-image lucid-clean-audit
# on GKE: SNAPLEN=65535 make lucid-record SCEN=train / SCEN=train-blocked, then on the Mac:
make lucid-cloud-prep lucid-cloud-train lucid-cloud-test lucid-cloud-image && make gke-images
```

**Public pcaps.** These are downloaded from the [Canadian Institute for Cybersecurity](https://www.unb.ca/cic/datasets/) and are not part of this repository:
- CIC-IDS2017: `Friday-WorkingHours.pcap`
- CSE-CIC-IDS2018: the Wednesday 21 Feb capture

Once `data/lucid/*.data` exists, the raw pcaps are no longer needed.
