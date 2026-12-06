# SeatSurge Exp 5b - LUCID (adapted model) blocks, distributed flood (keep-alive)

```
experiment: SeatSurge Exp 5b - LUCID (adapted model) blocks, distributed flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v2 (model 10t-10n-adapted-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.244.2.0/24   legit range 10.244.1.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 32 pods x 25 req/s = 800 req/s (RATE=25 RAMP=180 DURATION=300, starts 60s after legit)
started: Thu  3 Dec 2026 00:52:16 CET
```

## Scaling (event-service)
```
max_replicas=3
time_to_max_s=173   (from legit start)
time_to_max_after_attack_s=113
pod_minutes=17.9
extra_pod_minutes=5.8   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  60s  attack start (32 pods x 25 req/s - keep-alive)
+ 372s  attack finished
+ 726s  legit traffic finished
+ 736s  run end
```

## Legit users DURING the attack (312 s window)
```
requests=31660.0   failed=993.0
worst P95=2017.5 ms   worst P99=2020.6 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           147549.0 of 168140.9  (87.8 %)
legit requests blocked (403, mistakes):  21597.9 of 73145.4  (29.5 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 170318.8, answered 200: 21335.0
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 79 (10 s each)   model per window: median 8 ms, max 160 ms
delay after the end of a window until LUCID decided: median 1.4 s, max 5.4 s
attack connections (samples) flagged: 35,240 of 45,708 (77.1%)
legit connections (samples) flagged:  2,770 of 8,432 (32.9%)
attacker IPs ever on the block list:  32 of 32   first listed 5 s after attack start (window start)
legit IPs ever on the block list:     3 of 10   (10.244.1.155, 10.244.1.156, 10.244.1.158)
attack windows with an attacker IP on the list: 26 of 31
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73055 requests, 21712 failed (29.72%)
Prometheus (approximate):       72967.9 requests, 21628.0 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261203-005355-1-bqlf8 http_req_duration..............: avg=6.33ms p(50)=373.29µs p(90)=4.61ms p(95)=6.33ms p(99)=16.08ms max=2.03s
  k6m-ss-users-20261203-005355-2-r6m7d http_req_duration..............: avg=11.81ms p(50)=955.5µs p(90)=4.87ms p(95)=7.17ms p(99)=23.19ms max=2.01s
  k6m-ss-users-20261203-005355-3-pt9bb http_req_duration..............: avg=14.26ms p(50)=3.08ms p(90)=5.6ms p(95)=7.78ms p(99)=26.11ms max=2.02s
  k6m-ss-users-20261203-005355-4-bzlmj http_req_duration..............: avg=11.76ms p(50)=1.09ms p(90)=5.49ms p(95)=7.87ms p(99)=25.74ms max=2.04s
  k6m-ss-users-20261203-005355-0-5hjzr http_req_duration..............: avg=14.26ms p(50)=3.06ms p(90)=6.01ms p(95)=8.44ms p(99)=28.03ms max=2.02s
  k6m-ss-users-20261203-005355-1-bqlf8 http_req_failed................: 55.12% 8009 out of 14529
  k6m-ss-users-20261203-005355-2-r6m7d http_req_failed................: 46.89% 6823 out of 14549
  k6m-ss-users-20261203-005355-3-pt9bb http_req_failed................: 0.20% 30 out of 14727
  k6m-ss-users-20261203-005355-4-bzlmj http_req_failed................: 46.81% 6821 out of 14571
  k6m-ss-users-20261203-005355-0-5hjzr http_req_failed................: 0.19% 29 out of 14679
```

## Attack (k6)
```
32 attacker pods, k6 totals: 167978 requests, 147406 failed (87.75%)
(per-pod k6 summaries are in k6-attack.log)
```
