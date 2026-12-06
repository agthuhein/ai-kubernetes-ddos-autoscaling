# SeatSurge Exp 5b - LUCID (clean model), distributed flood (keep-alive)

```
experiment: SeatSurge Exp 5b - LUCID (clean model), distributed flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v3 (model 10t-10n-clean-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 RECHECK=false TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.244.1.0/24   legit range 10.244.4.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 32 pods x 25 req/s = 800 req/s (RATE=25 RAMP=180 DURATION=300, starts 60s after legit)
started: Sun  6 Dec 2026 19:44:58 CET
```

## Scaling (event-service)
```
max_replicas=4
time_to_max_s=215   (from legit start)
time_to_max_after_attack_s=154
pod_minutes=21.6
extra_pod_minutes=10.0   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  61s  attack start (32 pods x 25 req/s - keep-alive)
+ 419s  attack finished
+ 728s  legit traffic finished
+ 738s  run end
```

## Legit users DURING the attack (358 s window)
```
requests=34322.6   failed=16925.9
worst P95=10774.0 ms   worst P99=11557.8 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           8849.2 of 80848.0  (10.9 %)
legit requests blocked (403, mistakes):  18653.6 of 71180.4  (26.2 %)
proxy could not reach the sidecar (polls): 62.0
k6 cross-check (attacker side): sent 83638.4, answered 200: 52751.8
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 80 (10 s each)   model per window: median 89 ms, max 71589 ms
delay after the end of a window until LUCID decided: median 2.0 s, max 169.2 s   <- detector fell behind real time
attack connections (samples) flagged: 27,034 of 76,889 (35.2%)
legit connections (samples) flagged:  23,336 of 68,568 (34.0%)
attacker IPs ever on the block list:  32 of 32   first listed 5 s after attack start (window start)
legit IPs ever on the block list:     8 of 10   (10.244.4.44, 10.244.4.47, 10.244.4.48, 10.244.4.49, 10.244.4.50, 10.244.4.51, 10.244.4.52, 10.244.4.53)
attack windows with an attacker IP on the list: 25 of 35
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  71669 requests, 32442 failed (45.27%)
Prometheus (approximate):       72075.4 requests, 32799.7 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261206-194637-1-8wfrx http_req_duration..............: avg=1.88s p(50)=3.5ms p(90)=10s p(95)=10.02s p(99)=10.2s max=12.09s
  k6m-ss-users-20261206-194637-2-fp4cw http_req_duration..............: avg=1.85s p(50)=4.13ms p(90)=10s p(95)=10.02s p(99)=10.17s max=10.88s
  k6m-ss-users-20261206-194637-3-557gd http_req_duration..............: avg=1.88s p(50)=3.95ms p(90)=10s p(95)=10.02s p(99)=10.18s max=11.77s
  k6m-ss-users-20261206-194637-4-mvdvm http_req_duration..............: avg=1.87s p(50)=3.95ms p(90)=10s p(95)=10.02s p(99)=10.2s max=11.32s
  k6m-ss-users-20261206-194637-0-8z6nt http_req_duration..............: avg=1.81s p(50)=4.07ms p(90)=10s p(95)=10.02s p(99)=10.31s max=11.77s
  k6m-ss-users-20261206-194637-1-8wfrx http_req_failed................: 49.92% 7169 out of 14359
  k6m-ss-users-20261206-194637-2-fp4cw http_req_failed................: 42.05% 6020 out of 14314
  k6m-ss-users-20261206-194637-3-557gd http_req_failed................: 46.25% 6641 out of 14356
  k6m-ss-users-20261206-194637-4-mvdvm http_req_failed................: 46.23% 6627 out of 14333
  k6m-ss-users-20261206-194637-0-8z6nt http_req_failed................: 41.83% 5985 out of 14307
```

## Attack (k6)
```
32 attacker pods, k6 totals: 82415 requests, 30445 failed (36.94%)
(per-pod k6 summaries are in k6-attack.log)
```
