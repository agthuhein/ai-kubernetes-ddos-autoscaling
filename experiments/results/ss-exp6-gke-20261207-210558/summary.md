# SeatSurge Exp 6 - LUCID (adapted model), legitimate traffic surge, NO attack

```
experiment: SeatSurge Exp 6 - LUCID (adapted model), legitimate traffic surge, NO attack
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v2 (model 10t-10n-adapted-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 RECHECK=false TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.24.3.0/24   legit range 10.24.2.0/24
legit:  ss-users.js 5 pods x (BASE=20 RATE=120 RAMP_UP=120 HOLD=180 RAMP_DOWN=60 MAXVU=200) = surge 100 -> 600 req/s
attack: none
started: Mon  7 Dec 2026 21:05:59 CET
```

## Scaling (event-service)
```
max_replicas=3
time_to_max_s=112   (from legit start)
time_to_max_after_attack_s=112
pod_minutes=19.9
extra_pod_minutes=11.9   (pods above 1)
```

## Events
```
+   0s  legit surge start (5 IPs - surge 100 -> 600 req/s)
+ 372s  legit traffic finished
+ 538s  run end
```

## Legit users DURING the surge (372 s window)
```
requests=175700.0   failed=0.0
worst P95=539.5 ms   worst P99=1021.5 ms   (worst moment during the surge, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           0.0 of 0.0  (?)
legit requests blocked (403, mistakes):  0.0 of 175472.5  (0.0 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 0.0, answered 200: 0.0
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 49 (10 s each)   model per window: median 26 ms, max 65 ms
delay after the end of a window until LUCID decided: median 6.3 s, max 10.1 s   <- detector fell behind real time
attack connections (samples) flagged: 0 of 0 (0.0%)
legit connections (samples) flagged:  486 of 7,651 (6.4%)
attacker IPs ever on the block list:  0 of 0
legit IPs ever on the block list:     0 of 10
attack windows with an attacker IP on the list: 0 of 37
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  174494 requests, 0 failed (0.00%)
Prometheus (approximate):       175700.0 requests, 0.0 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261207-210743-0-sfvn9 http_req_duration..............: avg=24.41ms p(50)=6.38ms p(90)=9.17ms p(95)=33.22ms p(99)=546.38ms max=2.43s
  k6m-ss-users-20261207-210743-1-xxf5c http_req_duration..............: avg=25.25ms p(50)=6.3ms p(90)=9.17ms p(95)=39.39ms p(99)=544.42ms max=2.57s
  k6m-ss-users-20261207-210743-2-x9dfv http_req_duration..............: avg=25.72ms p(50)=6.4ms p(90)=9.22ms p(95)=39.84ms p(99)=547.6ms max=2.5s
  k6m-ss-users-20261207-210743-3-b7x7f http_req_duration..............: avg=25.39ms p(50)=6.3ms p(90)=9.25ms p(95)=37.22ms p(99)=546.03ms max=2.08s
  k6m-ss-users-20261207-210743-4-6qlrd http_req_duration..............: avg=25.29ms p(50)=6.44ms p(90)=9.4ms p(95)=39.86ms p(99)=538.43ms max=1.95s
  k6m-ss-users-20261207-210743-0-sfvn9 http_req_failed................: 0.00% 0 out of 34891
  k6m-ss-users-20261207-210743-1-xxf5c http_req_failed................: 0.00% 0 out of 34895
  k6m-ss-users-20261207-210743-2-x9dfv http_req_failed................: 0.00% 0 out of 34876
  k6m-ss-users-20261207-210743-3-b7x7f http_req_failed................: 0.00% 0 out of 34948
  k6m-ss-users-20261207-210743-4-6qlrd http_req_failed................: 0.00% 0 out of 34884
```

## Attack (k6)
```
no attack in this run (legitimate surge only)
```
