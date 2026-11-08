# SeatSurge Exp 1 - Baseline (legit traffic only)

```
experiment: SeatSurge Exp 1 - Baseline (legit traffic only)
target: event-service pods
hpa: naive   target: 200 req/s per pod   block_attack: false   noise_fp: 0   noise_fn: 0
legit:  BASE=100 RATE=600 RAMP_UP=120 HOLD=180 RAMP_DOWN=60
attack: none
started: Sun Nov  8 21:42:28 CET 2026
```

## Scaling (event-service)
```
max_replicas=3
time_to_max_s=113   (from traffic start)
pod_minutes=21.8
extra_pod_minutes=13.2   (pods above 1)
```

## Events
```
+   0s  legit traffic start (BASE=100 RATE=600 RAMP_UP=120 HOLD=180 RAMP_DOWN=60)
+ 366s  legit traffic finished
+ 528s  run end
```

## Legit users (k6, all endpoints)
```
http_req_duration..............: avg=7.83ms p(50)=3.11ms p(90)=9.75ms  p(95)=24.63ms p(99)=123.57ms max=830.57ms
http_req_failed................: 0.00%  0 out of 174428
http_reqs......................: 174428 484.511525/s
dropped_iterations.............: 139    0.386103/s
checks_succeeded...: 100.00% 174428 out of 174428
```
