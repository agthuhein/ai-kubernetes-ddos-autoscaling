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
started: Thu  3 Dec 2026 22:11:42 CET
```

## Scaling (event-service)
```
max_replicas=3
time_to_max_s=113   (from legit start)
time_to_max_after_attack_s=113
pod_minutes=22.0
extra_pod_minutes=13.2   (pods above 1)
```

## Events
```
+   0s  legit surge start (5 IPs
+ 371s  legit traffic finished
+ 533s  run end
```

## Legit users DURING the surge (371 s window)
```
requests=175772.5   failed=0.0
worst P95=182.1 ms   worst P99=302.7 ms   (worst moment during the surge, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           0.0 of 0.0  (?)
legit requests blocked (403, mistakes):  0.0 of 177008.5  (0.0 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 0.0, answered 200: 0.0
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 49 (10 s each)   model per window: median 14 ms, max 76 ms
delay after the end of a window until LUCID decided: median 3.8 s, max 6.0 s
attack connections (samples) flagged: 0 of 0 (0.0%)
legit connections (samples) flagged:  485 of 6,250 (7.8%)
attacker IPs ever on the block list:  0 of 0
legit IPs ever on the block list:     0 of 10
attack windows with an attacker IP on the list: 0 of 37
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  174563 requests, 0 failed (0.00%)
Prometheus (approximate):       175772.5 requests, 0.0 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261203-221320-3-bwgjx http_req_duration..............: avg=3.72ms p(50)=2.96ms p(90)=5.79ms p(95)=8ms p(99)=26.31ms max=561.62ms
  k6m-ss-users-20261203-221320-4-rxcwg http_req_duration..............: avg=3.77ms p(50)=2.97ms p(90)=5.66ms p(95)=7.97ms p(99)=27.08ms max=202.56ms
  k6m-ss-users-20261203-221320-0-84t6x http_req_duration..............: avg=3.65ms p(50)=2.84ms p(90)=5.41ms p(95)=7.97ms p(99)=28.71ms max=447.06ms
  k6m-ss-users-20261203-221320-1-h7xr5 http_req_duration..............: avg=3.74ms p(50)=3.02ms p(90)=5.78ms p(95)=7.98ms p(99)=25.49ms max=166.96ms
  k6m-ss-users-20261203-221320-2-q4fzg http_req_duration..............: avg=3.82ms p(50)=3.04ms p(90)=5.76ms p(95)=7.99ms p(99)=25.92ms max=215.86ms
  k6m-ss-users-20261203-221320-3-bwgjx http_req_failed................: 0.00% 0 out of 34899
  k6m-ss-users-20261203-221320-4-rxcwg http_req_failed................: 0.00% 0 out of 34917
  k6m-ss-users-20261203-221320-0-84t6x http_req_failed................: 0.00% 0 out of 34919
  k6m-ss-users-20261203-221320-1-h7xr5 http_req_failed................: 0.00% 0 out of 34926
  k6m-ss-users-20261203-221320-2-q4fzg http_req_failed................: 0.00% 0 out of 34902
```

## Attack (k6)
```
no attack in this run (legitimate surge only)
```
