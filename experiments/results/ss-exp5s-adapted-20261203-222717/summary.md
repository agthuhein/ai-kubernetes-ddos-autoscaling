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
started: Thu  3 Dec 2026 22:27:17 CET
```

## Scaling (event-service)
```
max_replicas=2
time_to_max_s=52   (from legit start)
time_to_max_after_attack_s=52
pod_minutes=9.4
extra_pod_minutes=3.2   (pods above 1)
```

## Events
```
+   0s  legit surge start (5 IPs
+ 373s  legit traffic finished
+ 383s  run end
```

## Legit users DURING the surge (373 s window)
```
requests=172519.9   failed=134678.4
worst P95=4315.9 ms   worst P99=4362.7 ms   (worst moment during the surge, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           0.0 of 0.0  (?)
legit requests blocked (403, mistakes):  135032.9 of 172442.3  (78.3 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 0.0, answered 200: 0.0
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 44 (10 s each)   model per window: median 21 ms, max 218 ms
delay after the end of a window until LUCID decided: median 1.6 s, max 12.1 s   <- detector fell behind real time
attack connections (samples) flagged: 0 of 0 (0.0%)
legit connections (samples) flagged:  11,080 of 13,957 (79.4%)
attacker IPs ever on the block list:  0 of 0
legit IPs ever on the block list:     5 of 10   (10.244.3.89, 10.244.3.90, 10.244.3.91, 10.244.3.92, 10.244.3.93)
attack windows with an attacker IP on the list: 0 of 37
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  171450 requests, 134417 failed (78.40%)
Prometheus (approximate):       172519.9 requests, 134678.4 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261203-222855-0-lvjw4 http_req_duration..............: avg=19.39ms p(50)=201.6µs p(90)=3.68ms p(95)=10.81ms p(99)=514.01ms max=3.96s
  k6m-ss-users-20261203-222855-1-5nf2x http_req_duration..............: avg=18.7ms p(50)=157.83µs p(90)=3.65ms p(95)=10.5ms p(99)=470.77ms max=4.37s
  k6m-ss-users-20261203-222855-2-hrndw http_req_duration..............: avg=19.59ms p(50)=202.16µs p(90)=3.77ms p(95)=10.35ms p(99)=506.87ms max=3.94s
  k6m-ss-users-20261203-222855-3-cdnzj http_req_duration..............: avg=19.25ms p(50)=227.62µs p(90)=3.97ms p(95)=10.57ms p(99)=504.89ms max=3.47s
  k6m-ss-users-20261203-222855-4-69nnb http_req_duration..............: avg=18.29ms p(50)=163.41µs p(90)=3.82ms p(95)=10.86ms p(99)=449.65ms max=3.84s
  k6m-ss-users-20261203-222855-0-lvjw4 http_req_failed................: 78.38% 26884 out of 34296
  k6m-ss-users-20261203-222855-1-5nf2x http_req_failed................: 78.48% 26883 out of 34254
  k6m-ss-users-20261203-222855-2-hrndw http_req_failed................: 78.37% 26887 out of 34306
  k6m-ss-users-20261203-222855-3-cdnzj http_req_failed................: 78.37% 26882 out of 34299
  k6m-ss-users-20261203-222855-4-69nnb http_req_failed................: 78.38% 26881 out of 34295
```

## Attack (k6)
```
no attack in this run (legitimate surge only)
```
