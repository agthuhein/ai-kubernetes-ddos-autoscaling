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
started: Mon  7 Dec 2026 21:16:55 CET
```

## Scaling (event-service)
```
max_replicas=3
time_to_max_s=113   (from legit start)
time_to_max_after_attack_s=113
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
requests=175743.7   failed=19.7
worst P95=3676.6 ms   worst P99=3691.1 ms   (worst moment during the surge, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           0.0 of 0.0  (?)
legit requests blocked (403, mistakes):  0.0 of 177182.7  (0.0 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 0.0, answered 200: 0.0
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 48 (10 s each)   model per window: median 48 ms, max 162 ms
delay after the end of a window until LUCID decided: median 6.9 s, max 10.5 s   <- detector fell behind real time
attack connections (samples) flagged: 0 of 0 (0.0%)
legit connections (samples) flagged:  2,088 of 13,124 (15.9%)
attacker IPs ever on the block list:  0 of 0
legit IPs ever on the block list:     3 of 10   (10.24.2.179, 10.24.2.180, 10.24.2.182)
attack windows with an attacker IP on the list: 0 of 37
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  174548 requests, 32 failed (0.02%)
Prometheus (approximate):       175743.7 requests, 19.7 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261207-211838-0-6m48h http_req_duration..............: avg=61.01ms p(50)=6.51ms p(90)=21.78ms p(95)=234.39ms p(99)=1.42s max=3.36s
  k6m-ss-users-20261207-211838-1-ngxdl http_req_duration..............: avg=62.31ms p(50)=6.47ms p(90)=20.04ms p(95)=263.48ms p(99)=1.46s max=3.7s 
  k6m-ss-users-20261207-211838-2-689fn http_req_duration..............: avg=62.83ms p(50)=6.54ms p(90)=21.52ms p(95)=289ms p(99)=1.44s max=3.44s
  k6m-ss-users-20261207-211838-3-s6276 http_req_duration..............: avg=62.25ms p(50)=6.48ms p(90)=21.42ms p(95)=261.88ms p(99)=1.49s max=3.45s
  k6m-ss-users-20261207-211838-4-sbk6s http_req_duration..............: avg=60.77ms p(50)=6.55ms p(90)=20.72ms p(95)=199.58ms p(99)=1.51s max=3.69s
  k6m-ss-users-20261207-211838-0-6m48h http_req_failed................: 0.01% 4 out of 34938
  k6m-ss-users-20261207-211838-1-ngxdl http_req_failed................: 0.02% 9 out of 34911
  k6m-ss-users-20261207-211838-2-689fn http_req_failed................: 0.02% 7 out of 34870
  k6m-ss-users-20261207-211838-3-s6276 http_req_failed................: 0.01% 5 out of 34892
  k6m-ss-users-20261207-211838-4-sbk6s http_req_failed................: 0.02% 7 out of 34937
```

## Attack (k6)
```
no attack in this run (legitimate surge only)
```
