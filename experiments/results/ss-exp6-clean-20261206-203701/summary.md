# SeatSurge Exp 6 - LUCID (clean model), legitimate traffic surge, NO attack

```
experiment: SeatSurge Exp 6 - LUCID (clean model), legitimate traffic surge, NO attack
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v3 (model 10t-10n-clean-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 RECHECK=false TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.244.1.0/24   legit range 10.244.4.0/24
legit:  ss-users.js 5 pods x (BASE=20 RATE=120 RAMP_UP=120 HOLD=180 RAMP_DOWN=60 MAXVU=200) = surge 100 -> 600 req/s
attack: none
started: Sun  6 Dec 2026 20:37:02 CET
```

## Scaling (event-service)
```
max_replicas=3
time_to_max_s=291   (from legit start)
time_to_max_after_attack_s=291
pod_minutes=15.9
extra_pod_minutes=7.2   (pods above 1)
```

## Events
```
+   0s  legit surge start (5 IPs - surge 100 -> 600 req/s)
+ 374s  legit traffic finished
+ 536s  run end
```

## Legit users DURING the surge (374 s window)
```
requests=175208.4   failed=115803.6
worst P95=10003.7 ms   worst P99=10003.7 ms   (worst moment during the surge, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           0.0 of 0.0  (?)
legit requests blocked (403, mistakes):  115143.3 of 173313.6  (66.4 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 0.0, answered 200: 0.0
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 50 (10 s each)   model per window: median 12 ms, max 498 ms
delay after the end of a window until LUCID decided: median 1.7 s, max 16.4 s   <- detector fell behind real time
attack connections (samples) flagged: 0 of 0 (0.0%)
legit connections (samples) flagged:  4,355 of 17,349 (25.1%)
attacker IPs ever on the block list:  0 of 0
legit IPs ever on the block list:     5 of 10   (10.244.4.79, 10.244.4.80, 10.244.4.81, 10.244.4.82, 10.244.4.83)
attack windows with an attacker IP on the list: 0 of 38
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  172217 requests, 114668 failed (66.58%)
Prometheus (approximate):       174359.3 requests, 115803.5 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261206-203841-0-474wz http_req_duration..............: avg=64.13ms p(50)=188.08µs p(90)=74.57ms p(95)=250.01ms p(99)=1.36s max=10s 
  k6m-ss-users-20261206-203841-1-dc749 http_req_duration..............: avg=61.78ms p(50)=190.95µs p(90)=75.41ms p(95)=244.73ms p(99)=1.35s max=10s 
  k6m-ss-users-20261206-203841-2-7qkgb http_req_duration..............: avg=62.37ms p(50)=183.54µs p(90)=76.63ms p(95)=254.54ms p(99)=1.35s max=10s 
  k6m-ss-users-20261206-203841-3-qtsxx http_req_duration..............: avg=64.23ms p(50)=195µs p(90)=75.06ms p(95)=253.57ms p(99)=1.4s max=10s 
  k6m-ss-users-20261206-203841-4-llwbk http_req_duration..............: avg=65.13ms p(50)=212.77µs p(90)=77.47ms p(95)=258.95ms p(99)=1.39s max=10s 
  k6m-ss-users-20261206-203841-0-474wz http_req_failed................: 66.59% 22942 out of 34449
  k6m-ss-users-20261206-203841-1-dc749 http_req_failed................: 66.57% 22929 out of 34440
  k6m-ss-users-20261206-203841-2-7qkgb http_req_failed................: 66.58% 22935 out of 34443
  k6m-ss-users-20261206-203841-3-qtsxx http_req_failed................: 66.62% 22929 out of 34415
  k6m-ss-users-20261206-203841-4-llwbk http_req_failed................: 66.53% 22933 out of 34470
```

## Attack (k6)
```
no attack in this run (legitimate surge only)
```
