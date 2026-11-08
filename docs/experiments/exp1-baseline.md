# SeatSurge Exp 1 – Baseline (legit traffic only) — first valid run

Run folder: `experiments/results/ss-exp1-20261108-214228` (2026-11-08, 21:42 CET)

## Setup

- App: SeatSurge (gateway = detector proxy → Nginx; event-, user-, booking-service; MySQL 8.4)
- Scaled service: **event-service** (HPA 1–10 pods), user- and booking-service fixed at 1 pod
- HPA metric: `seatsurge_total_requests_per_second{backend="event"}` (naive, from the detector proxy), **target 200 req/s per pod**
  - target = 50 % of calibrated capacity of one pod with the full traffic mix (≈ 400 req/s, `PROFILE=users make calibrate`)
- HPA behaviour: scaleUp 0 s window, +100 % or +4 pods / 15 s; scaleDown 120 s window, −1 pod / 60 s
- Traffic (k6 `ss-users.js`, legit-load node): 100 → 600 req/s in 120 s, hold 180 s, down to 100 in 60 s
  - mix: 45 % event list, 30 % event details, 10 % search, 8 % venues, 5 % "my account", 2 % book + cancel; login once per virtual user
- Machine: MacBook Pro M3 Pro (5P + 6E cores), 18 GB; Docker Desktop VM 10 vCPU / 11 GiB; kind, 5 nodes
- Pod sizes: event-service 250m/1 CPU, 384/768 Mi; MySQL 500m/2 CPU, 1 Gi

## Results

| Metric                   | Value                                                                 |
| ------------------------ | --------------------------------------------------------------------- |
| Requests / errors        | 174,428 / **0 %**                                                     |
| Latency (all endpoints)  | P50 3.1 ms · P90 9.8 ms · **P95 24.6 ms · P99 123.6 ms** · max 831 ms |
| Max event-service pods   | **3** (reached 113 s after start)                                     |
| Scale-down to 1 pod      | ≈ 2.5 min after traffic ended                                         |
| Cost                     | 21.8 pod-minutes (13.2 above 1 pod)                                   |
| Load balancing over pods | 44 % / 33 % / 23 % (later pods lived shorter)                         |
| DB pool                  | no timeouts, longest wait 237 ms                                      |
| JVM GC                   | 0.9–1.7 s total per pod, longest pause 295 ms                         |
| Docker VM                | CPU avg 26 %, peak 46 %; ≥ 4.6 GiB memory free → laptop not the limit |

## Problems found and fixed before this run (lab-engineering findings)

Each one produced invalid Exp 1 runs first; all are worth a paragraph in the thesis (methodology / threats to validity).

1. **Database as hidden bottleneck** — with MySQL at 1 CPU the whole system capped at ≈ 430 req/s; adding app pods cannot help. Fix: MySQL 2 CPU. _Finding: an HPA on the app tier cannot fix a DB bottleneck._
2. **JVM below 1 CPU + strict liveness probe** — at 500m the pod restarted in a loop under load. Fix: 1 CPU, liveness timeout 5 s / 6 failures.
3. **Local port exhaustion** — new TCP connection per request (k6 and Go proxy → Nginx) hit ≈ 28k ports / 60 s TIME_WAIT ≈ 470 conn/s ("cannot assign requested address"). Fix: keep-alive in k6, idle-connection pool in the proxy.
4. **Load balancing with long-lived connections** — Nginx kept connections to old pods through the ClusterIP; new HPA pods got almost no traffic. Fix: headless Services + Nginx `resolve` (per-pod balancing, like ingress controllers).
5. **JVM cold start** — a new pod was "ready" but slow (JIT) and filled its DB pool → HTTP 500. Fix: warm-up (`WarmUpRunner`, ~2000 local requests before readiness).
6. **Slow disk commits (Docker on macOS)** — every write fsync'ed twice; booking writes used up event-service's 10 DB connections. Fix: `innodb_flush_log_at_trx_commit=2`, `sync_binlog=0`, binlog off (lab limitation, state it).
7. **Readiness check depending on the shared DB** — all pods flapped unready at once → 502 "no live upstreams". Fix: readiness = `readinessState` only.
8. **Nginx passive health checks** — one slow request removed a pod for 10 s (cascade). Fix: `max_fails=0` (ingress-nginx default).
9. **Calibrating with the wrong traffic** — browse-only capacity 600 req/s vs. full mix 400 req/s. Fix: calibrate with the same mix as the experiments.
10. **HPA cannot see suppressed demand** — when a downstream limit caps throughput, the request-rate metric stays low and the HPA does not scale.

## Next

- Repeat Exp 1 two more times (3 runs → report mean ± spread).
- Exp 2: attack script (HTTP flood from the attack-load node, lab only) + naive HPA.
