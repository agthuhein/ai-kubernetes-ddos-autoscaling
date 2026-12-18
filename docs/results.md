# Results

The tables below are means of 3 runs. They come from the `summary.md` files in [`../experiments/results/`](../experiments/results).

## Terms used in the tables

| Term | Meaning |
|---|---|
| **Attack stopped** | Share of attack requests blocked (HTTP 403) or limited (HTTP 429) before they reach the app. |
| **Max pods** | Highest number of `event-service` pods during the run (HPA range 1–10). |
| **Pod-min** | `event-service` pod-minutes over the whole run. This is the cost measure. |
| **Users hurt** | Share of real (legit) requests that failed or were wrongly blocked. |

**Traffic.**
- Real users send 100 req/s from 5 IPs for 12 min.
- The attack ramps to 800 req/s from 60 s to 240 s, then holds for 2 min.
- **a** = 1 attacker IP. **b** = 32 attacker IPs × 25 req/s.
- Exp 1 and Exp 6 have no attack: real traffic surges from 100 to 600 req/s.

**Best possible result.** Real users need 100 req/s and one pod handles 200 req/s. So the minimum is **1 pod**, about 11–12 pod-minutes per run.

---

## 1. Local (kind on MacBook Pro M3 Pro)

| Exp | Defence / attack | Attack stopped | Max pods | Pod-min | Users hurt |
|---|---|---|---|---|---|
| 1 | none / no attack (surge) | – | 3 | 21.4 | 0 % (P95 45 ms) |
| 2 | none / 1 IP | 0 % | 4.7 | 32.9 | 2.7 % failed during the attack (worst P95 7.9 s) |
| 3a | rate limit 30 req/s / 1 IP | 94.7 % | 1 | 12.2 | 0 % |
| 3b | rate limit 30 req/s / 32 IPs | 0 % | 5 | 37.2 | 0.4 % |
| 4a | LUCID public / 1 IP | 0 % | 3.7 | 27.0 | 6.3 % |
| 4b | LUCID public / 32 IPs | 1.7 % | 3.7 | 23.4 | 21.2 % |
| 5a | LUCID adapted / 1 IP | **100 %** | **1** | **12.2** | **0 %** |
| 5b | LUCID adapted / 32 IPs | 87.8 % | 3 | 17.7 | 22.7 % |
| 6 | LUCID adapted / no attack (surge) | – | 3 | 22.0 | 0 % in 2 of 3 runs; **78 % blocked in 1 run** |

### Variants of Exp 5 (local, adapted model)

| Variant | 5a stopped | 5a hurt | 5a pods / pod-min | 5b stopped | 5b hurt | 5b pods / pod-min |
|---|---|---|---|---|---|---|
| block (default) | 100 % | 0 % | 1 / 12.2 | 87.8 % | 22.7 % | 3 / 17.7 |
| block + re-check (`RECHECK=true BLOCK_TTL=60`) | 42.2 % | 13.5 % | 4.7 / 31.0 | 63.5 % | 20.8 % | 4.0 / 27.6 |
| limit flagged IPs to 10 req/s (`ACTION=limit`) | 98.2 % | 0 % | 1 / 12.2 | 6.3 % | 32.7 % | 3 / 19.0 |

### Clean model (after the bias audit), local

| | Exp 5a | Exp 5b | Exp 6 (surge) |
|---|---|---|---|
| Attack stopped | 83.1 % (2 of 3 runs at 93 %) | 28.4 % | – |
| Users hurt | 14.0 % failed | 47.6 % failed | 73.6 % blocked (all 3 runs) |
| Max pods / pod-min | 2 / 15.3 | 3.7 / 21.4 | 3 / 14.7 |

None of the criteria set before the runs was met. The audit removed two shortcuts in the training data:
- content differences between attack and legit requests
- the "blocked client keeps sending" loop

Without those shortcuts the model has only per-connection rate and timing to go on. By that measure, a busy legit client looks like a flood.

---

## 2. Cloud (GKE, europe-west4-a)

Same scripts, traffic and timelines as locally. The HPA target of 200 req/s per pod was calibrated again in the cloud and came out the same. MySQL runs with 4 vCPU in the cloud. The adapted model here is the **laptop-trained** one, used without retraining.

| Exp | Defence / attack | Attack stopped | Max pods | Pod-min | Users hurt |
|---|---|---|---|---|---|
| 1 | none / no attack (surge) | – | 3 | 19.3 | 0.02 % (P95 1.40 s) |
| 2 | none / 1 IP | 0 % | 4.7 | 31.2 | 0.35 % (P95 4.41 s) |
| 3a | rate limit 30 req/s / 1 IP | 94.7 % | 1 | 11.0 | 0 % |
| 3b | rate limit 30 req/s / 32 IPs | 0 % | 4.7 | 31.2 | 0.18 % |
| 4a | LUCID public / 1 IP | 0 % | 5 | 33.7 | 0.34 % |
| 5a | LUCID adapted (laptop) / 1 IP | **21.0 %** | **5** | **32.2** | **8.4 %** |
| 5b | LUCID adapted (laptop) / 32 IPs | 38.5 % | 4.7 | 27.2 | 11.2 % |
| 6 | LUCID adapted (laptop) / no attack (surge) | – | 3 | 20.0 | 0 % (3 of 3 runs) |

### Cloud model: LUCID retrained on GKE recordings

| | Exp 5a (1 IP) | Exp 5b (32 IPs) |
|---|---|---|
| Attack stopped | **99.8 %** (99.7–100) | 15.8 % (4.8–30.1) |
| Max pods | **1** | 5 |
| Pod-min | **11.3** | 31.5 |
| Users hurt | **0 %** | 2.2 % |

Criteria set before the runs:
- **5a (passed):** at least 90 % stopped with about 0 users hurt.
- **5b (failed):** more than 38.5 % stopped and fewer than 11.2 % users hurt. Fewer users were hurt, but only 15.8 % of the attack was stopped.

---

## 3. Offline detection (prepared test splits)

| Model, tested on | TPR | FPR | F1 |
|---|---|---|---|
| Public model, public 2017 / 2018 test split | 100 % / 99.99 % | 0.38 % / 0.84 % | 0.998 / 0.996 |
| Laptop (adapted) model, laptop test split | 96.6 % | 28.8 % | 0.86 |
| Laptop model, all cloud samples | 24.5 % | 30.5 % | 0.32 |
| Cloud model, cloud test split | 72.4 % | 2.3 % | 0.83 |
| Cloud model, laptop test split | 24.9 % | 6.0 % | 0.38 |

The failure goes both ways: each environment's model fails on the other environment's traffic.

What changed between laptop and cloud traffic:
- The TCP window size alone separates them perfectly.
- Attack flows on the overloaded laptop were short bursts. In the cloud they look like normal traffic.

Changing any single feature to its laptop value does not explain the failure. The whole traffic pattern shifted.

Each model's `test-results.md` in [`../models/lucid/runs/`](../models/lucid/runs) has the full numbers.

---

## 4. What the results mean

1. **The HPA scales for whatever it counts.** If the metric counts only requests a defence lets through, the cost under attack can fall to the minimum (1 pod), locally and in the cloud.
2. **Rate limiting:**
   - It is simple, needs no training and behaves the same in both environments.
   - It fails as soon as each attacker IP stays under the limit.
   - A limit low enough to catch such bots would also hit shared-IP users.
3. **LUCID:**
   - It helps only after adaptation to the environment it protects.
   - The adaptation does not move with the application, even from laptop to cloud.
   - Retraining in each environment is an operational cost that rate limiting does not have.
4. **The open problem.** A distributed flood whose per-IP rate looks like a real user's defeats both per-source defences. Detecting it would need features that look across flows or IPs together, or several layers of defence (future work).
5. **Limitation of this testbed.** Each of the 5 legit k6 pods stands for many users, sending 20–120 req/s per IP. This makes per-IP defences look worse in the surge tests than they would against a real crowd spread over many IPs.
