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
started: Thu  3 Dec 2026 22:56:17 CET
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
+  60s  attack start (1 pod x 800 req/s - keep-alive)
+ 372s  attack finished
+ 733s  legit traffic finished
+ 743s  run end
```

## Legit users DURING the attack (312 s window)
```
requests=31760.8   failed=0.0
worst P95=231.3 ms   worst P99=280.3 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests from listed IPs:          168566.7 of 168648.0  (100.0 %)
  of these limited (429):                 165596.2  (98.2 % of all attack requests stopped)
legit requests from listed IPs (mistakes): 0.0 of 73774.6  (0.0 %)
  of these limited (429):                 0.0  (0.0 % of all legit requests stopped)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 169391.6, answered 200: 3038.3
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 80 (10 s each)   model per window: median 11 ms, max 65 ms
delay after the end of a window until LUCID decided: median 1.7 s, max 3.9 s
attack connections (samples) flagged: 5,772 of 6,032 (95.7%)
legit connections (samples) flagged:  308 of 7,900 (3.9%)
attacker IPs ever on the block list:  1 of 1   first listed -5 s after attack start (window start)
legit IPs ever on the block list:     0 of 10
attack windows with an attacker IP on the list: 31 of 31
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73478 requests, 0 failed (0.00%)
Prometheus (approximate):       73478.4 requests, 0.0 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261203-225756-1-5fqgz http_req_duration..............: avg=3.51ms p(50)=2.64ms p(90)=4.86ms p(95)=6.77ms p(99)=23.73ms max=298.72ms
  k6m-ss-users-20261203-225756-2-qlzdw http_req_duration..............: avg=3.34ms p(50)=2.52ms p(90)=4.56ms p(95)=6.67ms p(99)=23.48ms max=399.79ms
  k6m-ss-users-20261203-225756-3-swgwd http_req_duration..............: avg=3.55ms p(50)=2.67ms p(90)=4.94ms p(95)=7.17ms p(99)=23.58ms max=333.97ms
  k6m-ss-users-20261203-225756-4-rzbfx http_req_duration..............: avg=3.32ms p(50)=2.54ms p(90)=4.58ms p(95)=6.8ms p(99)=24.65ms max=323.15ms
  k6m-ss-users-20261203-225756-0-wwmjs http_req_duration..............: avg=3.66ms p(50)=2.75ms p(90)=5.08ms p(95)=7.33ms p(99)=25.95ms max=377.29ms
  k6m-ss-users-20261203-225756-1-5fqgz http_req_failed................: 0.00% 0 out of 14709
  k6m-ss-users-20261203-225756-2-qlzdw http_req_failed................: 0.00% 0 out of 14685
  k6m-ss-users-20261203-225756-3-swgwd http_req_failed................: 0.00% 0 out of 14693
  k6m-ss-users-20261203-225756-4-rzbfx http_req_failed................: 0.00% 0 out of 14689
  k6m-ss-users-20261203-225756-0-wwmjs http_req_failed................: 0.00% 0 out of 14702
```

## Attack (k6)
```
  k6-ss-attack-flood-20261203-225856-xgnbf http_req_duration..............: avg=371.83µs p(50)=115.58µs p(90)=347.41µs p(95)=663.12µs p(99)=4.28ms max=213.76ms
  k6-ss-attack-flood-20261203-225856-xgnbf http_req_failed................: 98.19% 164956 out of 167996
```
