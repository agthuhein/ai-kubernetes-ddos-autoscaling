# SeatSurge Exp 5s - LUCID (adapted model), legitimate traffic surge, NO attack

```
experiment: SeatSurge Exp 5s - LUCID (adapted model), legitimate traffic surge, NO attack
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v2 (model 10t-10n-adapted-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 RECHECK=false TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.244.4.0/24   legit range 10.244.3.0/24
legit:  ss-users.js 5 pods x (BASE=20 RATE=120 RAMP_UP=120 HOLD=180 RAMP_DOWN=60 MAXVU=200) = surge 100 -> 600 req/s
attack: none
started: Thu  3 Dec 2026 22:01:06 CET
```

## Scaling (event-service)
```
max_replicas=3
time_to_max_s=112   (from legit start)
time_to_max_after_attack_s=112
pod_minutes=22.0
extra_pod_minutes=13.2   (pods above 1)
```

## Events
```
+   0s  legit surge start (5 IPs
+ 372s  legit traffic finished
+ 533s  run end
```

## Legit users DURING the surge (372 s window)
```
requests=175816.1   failed=0.0
worst P95=130.4 ms   worst P99=143.9 ms   (worst moment during the surge, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           0.0 of 0.0  (?)
legit requests blocked (403, mistakes):  0.0 of 176936.7  (0.0 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 0.0, answered 200: 0.0
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 48 (10 s each)   model per window: median 13 ms, max 61 ms
delay after the end of a window until LUCID decided: median 4.2 s, max 5.8 s
attack connections (samples) flagged: 0 of 0 (0.0%)
legit connections (samples) flagged:  466 of 6,250 (7.5%)
attacker IPs ever on the block list:  0 of 0
legit IPs ever on the block list:     0 of 10
attack windows with an attacker IP on the list: 0 of 37
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  174600 requests, 0 failed (0.00%)
Prometheus (approximate):       175816.1 requests, 0.0 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261203-220245-0-986n5 http_req_duration..............: avg=3.78ms p(50)=2.99ms p(90)=5.59ms p(95)=7.89ms p(99)=29.36ms max=678.77ms
  k6m-ss-users-20261203-220245-1-7nxqt http_req_duration..............: avg=3.73ms p(50)=2.84ms p(90)=5.48ms p(95)=8.02ms p(99)=30.17ms max=694.17ms
  k6m-ss-users-20261203-220245-2-npsld http_req_duration..............: avg=3.81ms p(50)=2.98ms p(90)=5.64ms p(95)=7.86ms p(99)=30.28ms max=219.53ms
  k6m-ss-users-20261203-220245-3-mtsvn http_req_duration..............: avg=3.66ms p(50)=2.84ms p(90)=5.44ms p(95)=7.67ms p(99)=29.48ms max=723.76ms
  k6m-ss-users-20261203-220245-4-6n2cq http_req_duration..............: avg=3.47ms p(50)=2.66ms p(90)=5.15ms p(95)=7.59ms p(99)=29.89ms max=179.61ms
  k6m-ss-users-20261203-220245-0-986n5 http_req_failed................: 0.00% 0 out of 34920
  k6m-ss-users-20261203-220245-1-7nxqt http_req_failed................: 0.00% 0 out of 34925
  k6m-ss-users-20261203-220245-2-npsld http_req_failed................: 0.00% 0 out of 34914
  k6m-ss-users-20261203-220245-3-mtsvn http_req_failed................: 0.00% 0 out of 34923
  k6m-ss-users-20261203-220245-4-6n2cq http_req_failed................: 0.00% 0 out of 34918
```

## Attack (k6)
```
no attack in this run (legitimate surge only)
```
