# SeatSurge Exp 1 - Baseline (legit traffic only)

```
experiment: SeatSurge Exp 1 - Baseline (legit traffic only)
target: event-service pods
hpa: naive   target: 50 req/s per pod   block_attack: false   noise_fp: 0   noise_fn: 0
legit:  BASE=25 RATE=200 RAMP_UP=120 HOLD=180 RAMP_DOWN=60
attack: none
started: Sun Nov  8 16:39:45 CET 2026
```

## Scaling (event-service)
```
max_replicas=4
time_to_max_s=128   (from traffic start)
pod_minutes=29.8
extra_pod_minutes=20.3   (pods above 1)
```

## Events
```
+   0s  legit traffic start (BASE=25 RATE=200 RAMP_UP=120 HOLD=180 RAMP_DOWN=60)
+ 366s  legit traffic finished
+ 578s  run end
```

## Legit users (k6, all endpoints)
```
http_req_duration..............: avg=21.73ms p(50)=3.82ms p(90)=21.04ms p(95)=60.71ms p(99)=546.57ms max=2.22s
http_req_failed................: 0.00%  0 out of 57263
http_reqs......................: 57263  159.060138/s
dropped_iterations.............: 239    0.663873/s
checks_succeeded...: 100.00% 57263 out of 57263
```
