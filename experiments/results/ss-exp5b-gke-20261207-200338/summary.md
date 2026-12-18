# SeatSurge Exp 5b - LUCID (adapted model), distributed flood (keep-alive)

```
experiment: SeatSurge Exp 5b - LUCID (adapted model), distributed flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v2 (model 10t-10n-adapted-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 RECHECK=false TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.24.3.0/24   legit range 10.24.2.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 32 pods x 25 req/s = 800 req/s (RATE=25 RAMP=180 DURATION=300, starts 60s after legit)
started: Mon  7 Dec 2026 20:03:39 CET
```

## Scaling (event-service)
```
max_replicas=5
time_to_max_s=293   (from legit start)
time_to_max_after_attack_s=230
pod_minutes=29.8
extra_pod_minutes=18.8   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  63s  attack start (32 pods x 25 req/s - keep-alive)
+ 387s  attack finished
+ 728s  legit traffic finished
+ 739s  run end
```

## Legit users DURING the attack (324 s window)
```
requests=33035.0   failed=2884.5
worst P95=8200.6 ms   worst P99=8200.6 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           42740.8 of 167366.3  (25.5 %)
legit requests blocked (403, mistakes):  23536.6 of 73374.4  (32.1 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 169307.3, answered 200: 125631.1
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 80 (10 s each)   model per window: median 24 ms, max 638 ms
delay after the end of a window until LUCID decided: median 2.0 s, max 20.5 s   <- detector fell behind real time
attack connections (samples) flagged: 11,437 of 45,431 (25.2%)
legit connections (samples) flagged:  3,321 of 13,951 (23.8%)
attacker IPs ever on the block list:  32 of 32   first listed 90 s after attack start (window start)
legit IPs ever on the block list:     5 of 10   (10.24.2.139, 10.24.2.140, 10.24.2.141, 10.24.2.142, 10.24.2.143)
attack windows with an attacker IP on the list: 19 of 32
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73059 requests, 23604 failed (32.31%)
Prometheus (approximate):       72933.3 requests, 23523.6 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261207-200524-4-jpht2 http_req_duration..............: avg=104.32ms p(50)=3.51ms p(90)=10.94ms p(95)=63ms p(99)=4.13s max=7.83s
  k6m-ss-users-20261207-200524-0-fk9hq http_req_duration..............: avg=95.59ms p(50)=3.39ms p(90)=10.91ms p(95)=62.07ms p(99)=4.02s max=7.08s
  k6m-ss-users-20261207-200524-1-7kk2p http_req_duration..............: avg=88.95ms p(50)=4ms p(90)=10.92ms p(95)=54.07ms p(99)=3.61s max=8.2s 
  k6m-ss-users-20261207-200524-2-sss9s http_req_duration..............: avg=94.68ms p(50)=3.39ms p(90)=11.01ms p(95)=53.8ms p(99)=3.94s max=7.24s
  k6m-ss-users-20261207-200524-3-d99j4 http_req_duration..............: avg=97.2ms p(50)=3.76ms p(90)=11.06ms p(95)=58.11ms p(99)=3.66s max=7.11s
  k6m-ss-users-20261207-200524-4-jpht2 http_req_failed................: 34.17% 4993 out of 14608
  k6m-ss-users-20261207-200524-0-fk9hq http_req_failed................: 34.24% 5008 out of 14622
  k6m-ss-users-20261207-200524-1-7kk2p http_req_failed................: 25.85% 3782 out of 14630
  k6m-ss-users-20261207-200524-2-sss9s http_req_failed................: 37.09% 5407 out of 14575
  k6m-ss-users-20261207-200524-3-d99j4 http_req_failed................: 30.18% 4414 out of 14624
```

## Attack (k6)
```
32 attacker pods, k6 totals: 167042 requests, 42722 failed (25.58%)
(per-pod k6 summaries are in k6-attack.log)
```
