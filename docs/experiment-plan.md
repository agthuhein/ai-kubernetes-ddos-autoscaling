# Thesis Experiment Plan (final)

Thesis: *AI-Assisted Security-Aware Autoscaling for Kubernetes Microservices Under DDoS Attacks*.
Last updated 2026-12-18: final. Results are in [`results.md`](results.md).

## Research questions
1. **RQ1:** Can an existing DDoS detection model (LUCID) be adapted to a Kubernetes environment, and how accurate is it there?
2. **RQ2:** Does AI-assisted autoscaling reduce unnecessary pods compared with the standard HPA?
3. **RQ3:** What is the effect on legitimate users (latency, errors, SLA violations)?

## Testbed
Two environments, with the same scripts and traffic: **kind** on a MacBook Pro M3 Pro and **GKE** (europe-west4-a). In kind: 1 control plane + nodes labelled `testbed/role` = `app`,
`legit-load`, `attack-load`, `monitoring`. k6 runs inside the cluster, so legit and attack
traffic come from different pod IP ranges (no NAT); the ranges are only used as the truth for
counting mistakes. Application: SeatSurge (Spring Boot microservices + MySQL) behind a gateway
pod with the detector proxy (Go) and Nginx.

```
client ──► [ detector proxy ] ──► [ Nginx ] ──► event-service (HPA 1-10 pods)
                │    ▲
   metrics per  │    │ attack-IP list (Exp 4-6)
   verdict      ▼    │
          Prometheus  [ LUCID sidecar: packet capture → 11 features → CNN ]
                │
   prometheus-adapter ──► HPA scales on: all requests (Exp 1, 2) |
                                         requests that pass the rate limit (Exp 3) |
                                         requests LUCID calls legit (Exp 4-6)
```

## Scenarios
- **Normal / legitimate surge** (no attack): Exp 1, Exp 6.
- **DDoS + legit traffic**: Exp 2-5. Legit 100 req/s for 12 min from 5 IPs; HTTP flood from
  60 s, 0 → 800 req/s over 3 min, held 2 min. **a** = 1 attacker IP, **b** = 32 attacker IPs.

## Experiments
| Exp | Defence | Command |
|---|---|---|
| 1 | none, standard HPA (baseline) | `make exp1` |
| 2 | none, standard HPA under attack | `make exp2` |
| 3 | per-IP rate limiting, 30 req/s (today's common defence) | `make exp3a` / `exp3b` |
| 4 | LUCID, public model (original paper data) | `make exp4a` / `exp4b` |
| 5 | LUCID, adapted model (public + SeatSurge data): block; variants re-check and limit | `make exp5a` / `exp5b` |
| 6 | LUCID, adapted model, legitimate surge (false-alarm test) | `make exp6` |

Each experiment is run at least 3 times; results are reported as mean (and spread).

## Metrics
- Detection: accuracy, precision, recall (TPR), F1, false-positive rate (offline on test
  recordings; live as attack/legit requests blocked).
- Cost: max pods, pod-minutes, CPU/memory.
- Users: legit P95/P99 latency, legit error rate, SLA violations.

## Cloud phase (7–10 Dec 2026)
- Exp 1–6 were repeated on GKE with the laptop-trained models (3 runs each). The results folders end in `-gke-*`.
- The HPA target was calibrated again in the cloud and stayed at 200 req/s per pod. MySQL got 4 vCPU.
- The laptop-adapted LUCID model did not transfer to the cloud (Exp 5a: 21 % of the attack stopped, compared with 100 % locally).
- LUCID was retrained on GKE recordings: the cloud model, `make exp5a LUCID_MODEL=cloud`.
  - Exp 5a: 99.8 % stopped, 1 pod, 0 % users hurt. This passed the criterion set before the run.
  - Exp 5b: 15.8 % stopped. This failed the criterion.

## Status
All experiments are finished. Success criteria were fixed before each variant was run, and every result is reported, passed or failed. Future work:
- the distributed flood (features that look across flows or IPs)
- a layered defence
- Yo-Yo attacks

## History
Until 2026-12-05 the plan also had two simulated-detector experiments: a "perfect" oracle
detector (old Exp 3) and the oracle with 5/10/20 % random errors (old Exp 4). They were dropped
after supervisor feedback: the real LUCID results (Exp 4-6) show how a real detector errs
(errors come in bursts and lock in), which random noise does not. The rate-limiting experiment
(old Exp 6) became Exp 3, the LUCID runs (old Exp 5) became Exp 4-6. The old state is kept in
the Git tag `before-renumber`. A YoYo-attack phase was planned but is out of scope (future work).
