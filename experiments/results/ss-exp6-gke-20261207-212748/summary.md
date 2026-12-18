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
started: Mon  7 Dec 2026 21:27:50 CET
```

## Scaling (event-service)
```
max_replicas=3
time_to_max_s=113   (from legit start)
time_to_max_after_attack_s=113
pod_minutes=20.2
extra_pod_minutes=12.1   (pods above 1)
```

## Events
```
+   0s  legit surge start (5 IPs - surge 100 -> 600 req/s)
+ 371s  legit traffic finished
+ 547s  run end
```

## Legit users DURING the surge (371 s window)
```
requests=175784.6   failed=4.0
worst P95=3266.8 ms   worst P99=3266.8 ms   (worst moment during the surge, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           0.0 of 0.0  (?)
legit requests blocked (403, mistakes):  0.0 of 176839.0  (0.0 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 0.0, answered 200: 0.0
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 48 (10 s each)   model per window: median 34 ms, max 89 ms
delay after the end of a window until LUCID decided: median 6.8 s, max 10.1 s   <- detector fell behind real time
attack connections (samples) flagged: 0 of 0 (0.0%)
legit connections (samples) flagged:  1,044 of 10,361 (10.1%)
attacker IPs ever on the block list:  0 of 0
legit IPs ever on the block list:     0 of 10
attack windows with an attacker IP on the list: 0 of 37
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  174576 requests, 9 failed (0.01%)
Prometheus (approximate):       175784.6 requests, 4.0 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261207-212934-2-fqpmr http_req_duration..............: avg=38.71ms p(50)=6.35ms p(90)=13.47ms p(95)=85.04ms p(99)=904.32ms max=3.26s
  k6m-ss-users-20261207-212934-3-hq4qw http_req_duration..............: avg=39.78ms p(50)=6.27ms p(90)=14.56ms p(95)=91.34ms p(99)=903.43ms max=2.89s
  k6m-ss-users-20261207-212934-4-82vjv http_req_duration..............: avg=39.63ms p(50)=6.32ms p(90)=16.07ms p(95)=87.61ms p(99)=915.54ms max=3.21s
  k6m-ss-users-20261207-212934-0-l6n5j http_req_duration..............: avg=39.46ms p(50)=6.35ms p(90)=14.83ms p(95)=92.27ms p(99)=897.08ms max=3.09s
  k6m-ss-users-20261207-212934-1-l6xgf http_req_duration..............: avg=39.35ms p(50)=6.32ms p(90)=15.04ms p(95)=91.4ms p(99)=892.2ms max=2.96s
  k6m-ss-users-20261207-212934-2-fqpmr http_req_failed................: 0.00% 3 out of 34945
  k6m-ss-users-20261207-212934-3-hq4qw http_req_failed................: 0.00% 0 out of 34912
  k6m-ss-users-20261207-212934-4-82vjv http_req_failed................: 0.00% 3 out of 34895
  k6m-ss-users-20261207-212934-0-l6n5j http_req_failed................: 0.00% 2 out of 34913
  k6m-ss-users-20261207-212934-1-l6xgf http_req_failed................: 0.00% 1 out of 34911
```

## Attack (k6)
```
no attack in this run (legitimate surge only)
```
