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
started: Sun  6 Dec 2026 21:03:49 CET
```

## Scaling (event-service)
```
max_replicas=3
time_to_max_s=246   (from legit start)
time_to_max_after_attack_s=246
pod_minutes=15.7
extra_pod_minutes=7.9   (pods above 1)
```

## Events
```
+   0s  legit surge start (5 IPs - surge 100 -> 600 req/s)
+ 373s  legit traffic finished
+ 474s  run end
```

## Legit users DURING the surge (373 s window)
```
requests=174227.5   failed=132538.7
worst P95=953.3 ms   worst P99=997.1 ms   (worst moment during the surge, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           0.0 of 0.0  (?)
legit requests blocked (403, mistakes):  131699.9 of 172534.0  (76.3 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 0.0, answered 200: 0.0
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 48 (10 s each)   model per window: median 12 ms, max 61 ms
delay after the end of a window until LUCID decided: median 1.6 s, max 13.4 s   <- detector fell behind real time
attack connections (samples) flagged: 0 of 0 (0.0%)
legit connections (samples) flagged:  3,617 of 7,676 (47.1%)
attacker IPs ever on the block list:  0 of 0
legit IPs ever on the block list:     5 of 10   (10.244.4.100, 10.244.4.101, 10.244.4.102, 10.244.4.103, 10.244.4.99)
attack windows with an attacker IP on the list: 0 of 37
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  171837 requests, 131340 failed (76.43%)
Prometheus (approximate):       173933.0 requests, 132538.7 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261206-210528-0-rsdhn http_req_duration..............: avg=6.2ms p(50)=163.16µs p(90)=5.28ms p(95)=20.48ms p(99)=141.04ms max=961.61ms
  k6m-ss-users-20261206-210528-1-nzxxf http_req_duration..............: avg=6.41ms p(50)=175.41µs p(90)=5.63ms p(95)=19.83ms p(99)=151.64ms max=1s 
  k6m-ss-users-20261206-210528-2-sdgv9 http_req_duration..............: avg=6.75ms p(50)=172.12µs p(90)=5.49ms p(95)=19.82ms p(99)=151.38ms max=1.17s
  k6m-ss-users-20261206-210528-3-2h9px http_req_duration..............: avg=6.42ms p(50)=170.45µs p(90)=5.63ms p(95)=19.36ms p(99)=150.39ms max=1.08s
  k6m-ss-users-20261206-210528-4-29pnr http_req_duration..............: avg=6.3ms p(50)=173.29µs p(90)=5.51ms p(95)=18.54ms p(99)=140.35ms max=1s 
  k6m-ss-users-20261206-210528-0-rsdhn http_req_failed................: 77.60% 26685 out of 34386
  k6m-ss-users-20261206-210528-1-nzxxf http_req_failed................: 76.12% 26181 out of 34391
  k6m-ss-users-20261206-210528-2-sdgv9 http_req_failed................: 76.15% 26160 out of 34350
  k6m-ss-users-20261206-210528-3-2h9px http_req_failed................: 76.08% 26180 out of 34408
  k6m-ss-users-20261206-210528-4-29pnr http_req_failed................: 76.18% 26134 out of 34302
```

## Attack (k6)
```
no attack in this run (legitimate surge only)
```
