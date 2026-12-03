# SeatSurge Exp 5a - LUCID (adapted model) blocks, concentrated flood (keep-alive)

```
experiment: SeatSurge Exp 5a - LUCID (adapted model) blocks, concentrated flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v2 (model 10t-10n-adapted-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.244.2.0/24   legit range 10.244.1.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 1 pod x 800 req/s = 800 req/s (RATE=800 RAMP=180 DURATION=300, starts 60s after legit)
started: Thu  3 Dec 2026 00:10:11 CET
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
+ 370s  attack finished
+ 730s  legit traffic finished
+ 740s  run end
```

## Legit users DURING the attack (310 s window)
```
requests=31642.9   failed=0.0
worst P95=102.1 ms   worst P99=104.2 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           168949.7 of 169030.2  (100.0 %)
legit requests blocked (403, mistakes):  0.0 of 74056.6  (0.0 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 169393.8, answered 200: 54.0
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 79 (10 s each)   model per window: median 8 ms, max 36 ms
delay after the end of a window until LUCID decided: median 1.7 s, max 2.4 s
attack connections (samples) flagged: 5,834 of 6,034 (96.7%)
legit connections (samples) flagged:  290 of 7,900 (3.7%)
attacker IPs ever on the block list:  1 of 1   first listed -5 s after attack start (window start)
legit IPs ever on the block list:     0 of 10
attack windows with an attacker IP on the list: 30 of 30
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73557 requests, 0 failed (0.00%)
Prometheus (approximate):       73554.8 requests, 0.0 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261203-001150-3-tkshj http_req_duration..............: avg=2.48ms p(50)=2.52ms p(90)=3.74ms p(95)=4.67ms p(99)=8.86ms max=99.27ms 
  k6m-ss-users-20261203-001150-4-4x62m http_req_duration..............: avg=2.47ms p(50)=2.51ms p(90)=3.75ms p(95)=4.67ms p(99)=8.99ms max=104.75ms
  k6m-ss-users-20261203-001150-0-6pnzt http_req_duration..............: avg=2.74ms p(50)=2.79ms p(90)=4.01ms p(95)=4.75ms p(99)=8.6ms max=102.54ms
  k6m-ss-users-20261203-001150-1-kwgmt http_req_duration..............: avg=2.5ms p(50)=2.57ms p(90)=3.8ms p(95)=4.74ms p(99)=8.91ms max=99.74ms 
  k6m-ss-users-20261203-001150-2-llc7w http_req_duration..............: avg=2.47ms p(50)=2.57ms p(90)=3.67ms p(95)=4.47ms p(99)=8.57ms max=95.38ms 
  k6m-ss-users-20261203-001150-3-tkshj http_req_failed................: 0.00% 0 out of 14734
  k6m-ss-users-20261203-001150-4-4x62m http_req_failed................: 0.00% 0 out of 14706
  k6m-ss-users-20261203-001150-0-6pnzt http_req_failed................: 0.00% 0 out of 14726
  k6m-ss-users-20261203-001150-1-kwgmt http_req_failed................: 0.00% 0 out of 14703
  k6m-ss-users-20261203-001150-2-llc7w http_req_failed................: 0.00% 0 out of 14688
```

## Attack (k6)
```
  k6-ss-attack-flood-20261203-001250-wplws http_req_duration..............: avg=140.04µs p(50)=105µs p(90)=180.45µs p(95)=244.88µs p(99)=521.96µs max=50.09ms
  k6-ss-attack-flood-20261203-001250-wplws http_req_failed................: 99.95% 167918 out of 167998
```
