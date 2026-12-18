# SeatSurge Exp 5a - LUCID (cloud model), concentrated flood (keep-alive)

```
experiment: SeatSurge Exp 5a - LUCID (cloud model), concentrated flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v4 (model 10t-10n-cloud-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 RECHECK=false TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.28.3.0/24   legit range 10.28.2.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 1 pod x 800 req/s = 800 req/s (RATE=800 RAMP=180 DURATION=300, starts 60s after legit)
started: Thu 10 Dec 2026 23:14:07 CET
```

## Scaling (event-service)
```
max_replicas=1
time_to_max_s=n/a   (never scaled)
pod_minutes=11.3
extra_pod_minutes=0.0   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  62s  attack start (1 pod x 800 req/s - keep-alive)
+ 374s  attack finished
+ 736s  legit traffic finished
+ 748s  run end
```

## Legit users DURING the attack (312 s window)
```
requests=31821.5   failed=0.0
worst P95=115.3 ms   worst P99=122.4 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           168482.2 of 169011.4  (99.7 %)
legit requests blocked (403, mistakes):  0.0 of 74315.8  (0.0 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 169493.2, answered 200: 608.2
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 81 (10 s each)   model per window: median 12 ms, max 39 ms
delay after the end of a window until LUCID decided: median 2.1 s, max 3.6 s
attack connections (samples) flagged: 5,399 of 6,028 (89.6%)
legit connections (samples) flagged:  1 of 7,900 (0.0%)
attacker IPs ever on the block list:  1 of 1   first listed -3 s after attack start (window start)
legit IPs ever on the block list:     0 of 10
attack windows with an attacker IP on the list: 31 of 31
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73523 requests, 0 failed (0.00%)
Prometheus (approximate):       73513.2 requests, 0.0 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261210-231554-4-nntlt http_req_duration..............: avg=7.06ms p(50)=8ms p(90)=10.14ms p(95)=10.69ms p(99)=12.01ms max=123.78ms
  k6m-ss-users-20261210-231554-0-sssjn http_req_duration..............: avg=6.83ms p(50)=7.74ms p(90)=9.84ms p(95)=10.56ms p(99)=11.96ms max=93.64ms 
  k6m-ss-users-20261210-231554-1-qvqzq http_req_duration..............: avg=6.86ms p(50)=7.8ms p(90)=9.78ms p(95)=10.46ms p(99)=11.92ms max=120.82ms
  k6m-ss-users-20261210-231554-2-2jrmp http_req_duration..............: avg=6.77ms p(50)=7.63ms p(90)=9.72ms p(95)=10.46ms p(99)=11.95ms max=102.35ms
  k6m-ss-users-20261210-231554-3-f2492 http_req_duration..............: avg=7.08ms p(50)=8ms p(90)=10.13ms p(95)=10.74ms p(99)=12.13ms max=105.08ms
  k6m-ss-users-20261210-231554-4-nntlt http_req_failed................: 0.00% 0 out of 14735
  k6m-ss-users-20261210-231554-0-sssjn http_req_failed................: 0.00% 0 out of 14718
  k6m-ss-users-20261210-231554-1-qvqzq http_req_failed................: 0.00% 0 out of 14695
  k6m-ss-users-20261210-231554-2-2jrmp http_req_failed................: 0.00% 0 out of 14672
  k6m-ss-users-20261210-231554-3-f2492 http_req_failed................: 0.00% 0 out of 14703
```

## Attack (k6)
```
  k6-ss-attack-flood-20261210-231656-25td9 http_req_duration..............: avg=1.18ms p(50)=1.14ms p(90)=1.28ms p(95)=1.34ms p(99)=1.51ms max=14.64ms
  k6-ss-attack-flood-20261210-231656-25td9 http_req_failed................: 99.68% 167467 out of 167993
```
