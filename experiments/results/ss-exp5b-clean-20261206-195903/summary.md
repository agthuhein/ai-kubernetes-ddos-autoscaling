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
started: Sun  6 Dec 2026 19:59:03 CET
```

## Scaling (event-service)
```
max_replicas=3
time_to_max_s=159   (from legit start)
time_to_max_after_attack_s=99
pod_minutes=19.0
extra_pod_minutes=7.1   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  60s  attack start (32 pods x 25 req/s - keep-alive)
+ 384s  attack finished
+ 731s  legit traffic finished
+ 741s  run end
```

## Legit users DURING the attack (324 s window)
```
requests=32239.2   failed=18256.1
worst P95=10633.9 ms   worst P99=10663.9 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           48349.0 of 94635.2  (51.1 %)
legit requests blocked (403, mistakes):  24242.9 of 72732.7  (33.3 %)
proxy could not reach the sidecar (polls): 39.0
k6 cross-check (attacker side): sent 96115.6, answered 200: 26220.7
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 79 (10 s each)   model per window: median 91 ms, max 24118 ms
delay after the end of a window until LUCID decided: median 1.9 s, max 107.9 s   <- detector fell behind real time
attack connections (samples) flagged: 33,118 of 65,111 (50.9%)
legit connections (samples) flagged:  24,840 of 62,643 (39.7%)
attacker IPs ever on the block list:  32 of 32   first listed 5 s after attack start (window start)
legit IPs ever on the block list:     10 of 10   (10.244.4.54, 10.244.4.55, 10.244.4.56, 10.244.4.57, 10.244.4.58, 10.244.4.59, 10.244.4.60, 10.244.4.61, 10.244.4.62, 10.244.4.63)
attack windows with an attacker IP on the list: 26 of 32
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  72396 requests, 35337 failed (48.81%)
Prometheus (approximate):       72862.2 requests, 35783.2 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261206-200043-2-ln52w http_req_duration..............: avg=1.66s p(50)=3.85ms p(90)=10s p(95)=10s p(99)=10.06s max=10.61s
  k6m-ss-users-20261206-200043-3-pkgxg http_req_duration..............: avg=1.68s p(50)=3.57ms p(90)=10s p(95)=10s p(99)=10.06s max=10.45s
  k6m-ss-users-20261206-200043-4-xfs44 http_req_duration..............: avg=1.68s p(50)=3.93ms p(90)=10s p(95)=10s p(99)=10.08s max=10.83s
  k6m-ss-users-20261206-200043-0-xx9jv http_req_duration..............: avg=1.67s p(50)=3.36ms p(90)=10s p(95)=10s p(99)=10.09s max=10.75s
  k6m-ss-users-20261206-200043-1-86hth http_req_duration..............: avg=1.68s p(50)=3.12ms p(90)=10s p(95)=10s p(99)=10.07s max=10.68s
  k6m-ss-users-20261206-200043-2-ln52w http_req_failed................: 47.01% 6818 out of 14502
  k6m-ss-users-20261206-200043-3-pkgxg http_req_failed................: 48.47% 7004 out of 14450
  k6m-ss-users-20261206-200043-4-xfs44 http_req_failed................: 44.19% 6414 out of 14513
  k6m-ss-users-20261206-200043-0-xx9jv http_req_failed................: 52.74% 7622 out of 14450
  k6m-ss-users-20261206-200043-1-86hth http_req_failed................: 51.64% 7479 out of 14481
```

## Attack (k6)
```
32 attacker pods, k6 totals: 94373 requests, 68783 failed (72.88%)
(per-pod k6 summaries are in k6-attack.log)
```
