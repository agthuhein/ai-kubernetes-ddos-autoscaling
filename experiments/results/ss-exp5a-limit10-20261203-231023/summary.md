# SeatSurge Exp 5a - LUCID (adapted model, limit 10 req/s instead of block), concentrated flood (keep-alive)

```
experiment: SeatSurge Exp 5a - LUCID (adapted model, limit 10 req/s instead of block), concentrated flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v2 (model 10t-10n-adapted-v1), action limit to 10 req/s per listed IP (429)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 RECHECK=false TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.244.4.0/24   legit range 10.244.3.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 1 pod x 800 req/s = 800 req/s (RATE=800 RAMP=180 DURATION=300, starts 60s after legit)
started: Thu  3 Dec 2026 23:10:23 CET
```

## Scaling (event-service)
```
max_replicas=1
time_to_max_s=n/a   (never scaled)
pod_minutes=12.2
extra_pod_minutes=0.0   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  61s  attack start (1 pod x 800 req/s - keep-alive)
+ 373s  attack finished
+ 733s  legit traffic finished
+ 743s  run end
```

## Legit users DURING the attack (312 s window)
```
requests=31804.1   failed=0.0
worst P95=152.6 ms   worst P99=156.3 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests from listed IPs:          168441.3 of 168522.6  (100.0 %)
  of these limited (429):                 165473.0  (98.2 % of all attack requests stopped)
legit requests from listed IPs (mistakes): 0.0 of 73841.2  (0.0 %)
  of these limited (429):                 0.0  (0.0 % of all legit requests stopped)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 169390.4, answered 200: 3036.2
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 79 (10 s each)   model per window: median 10 ms, max 113 ms
delay after the end of a window until LUCID decided: median 1.6 s, max 3.4 s
attack connections (samples) flagged: 5,783 of 6,032 (95.9%)
legit connections (samples) flagged:  291 of 7,900 (3.7%)
attacker IPs ever on the block list:  1 of 1   first listed -5 s after attack start (window start)
legit IPs ever on the block list:     0 of 10
attack windows with an attacker IP on the list: 31 of 31
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73544 requests, 0 failed (0.00%)
Prometheus (approximate):       73554.8 requests, 0.0 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261203-231201-4-8g6c5 http_req_duration..............: avg=2.88ms p(50)=2.61ms p(90)=4.28ms p(95)=5.71ms p(99)=15.52ms max=143.26ms
  k6m-ss-users-20261203-231201-0-mzctq http_req_duration..............: avg=3.11ms p(50)=2.65ms p(90)=4.79ms p(95)=6.75ms p(99)=16.25ms max=238.21ms
  k6m-ss-users-20261203-231201-1-67fp4 http_req_duration..............: avg=3.29ms p(50)=2.81ms p(90)=5.13ms p(95)=6.94ms p(99)=16.04ms max=173.14ms
  k6m-ss-users-20261203-231201-2-87kgj http_req_duration..............: avg=2.98ms p(50)=2.62ms p(90)=4.39ms p(95)=5.77ms p(99)=14.76ms max=241.38ms
  k6m-ss-users-20261203-231201-3-x4x45 http_req_duration..............: avg=3.15ms p(50)=2.79ms p(90)=4.65ms p(95)=6.16ms p(99)=16.2ms max=220.34ms
  k6m-ss-users-20261203-231201-4-8g6c5 http_req_failed................: 0.00% 0 out of 14729
  k6m-ss-users-20261203-231201-0-mzctq http_req_failed................: 0.00% 0 out of 14699
  k6m-ss-users-20261203-231201-1-67fp4 http_req_failed................: 0.00% 0 out of 14687
  k6m-ss-users-20261203-231201-2-87kgj http_req_failed................: 0.00% 0 out of 14703
  k6m-ss-users-20261203-231201-3-x4x45 http_req_failed................: 0.00% 0 out of 14726
```

## Attack (k6)
```
  k6-ss-attack-flood-20261203-231302-xjfh8 http_req_duration..............: avg=304.6µs p(50)=115.66µs p(90)=316.33µs p(95)=566.97µs p(99)=3.58ms max=99.79ms
  k6-ss-attack-flood-20261203-231302-xjfh8 http_req_failed................: 98.19% 164957 out of 167997
```
