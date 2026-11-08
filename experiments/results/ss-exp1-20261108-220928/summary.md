# SeatSurge Exp 1 - Baseline (legit traffic only)

```
experiment: SeatSurge Exp 1 - Baseline (legit traffic only)
target: event-service pods
hpa: naive   target: 200 req/s per pod   block_attack: false   noise_fp: 0   noise_fn: 0
legit:  BASE=100 RATE=600 RAMP_UP=120 HOLD=180 RAMP_DOWN=60
attack: none
started: Sun Nov  8 22:09:28 CET 2026
```

## Scaling (event-service)
```
max_replicas=3
time_to_max_s=113   (from traffic start)
pod_minutes=21.2
extra_pod_minutes=12.8   (pods above 1)
```

## Events
```
+   0s  legit traffic start (BASE=100 RATE=600 RAMP_UP=120 HOLD=180 RAMP_DOWN=60)
+ 366s  legit traffic finished
+ 518s  run end
```

## Legit users (k6, all endpoints)
```
http_req_duration..............: avg=16.12ms p(50)=3.16ms p(90)=30.43ms p(95)=77.64ms p(99)=247.82ms max=1.54s
http_req_failed................: 0.00%  0 out of 174324
http_reqs......................: 174324 484.22367/s
dropped_iterations.............: 277    0.769429/s
checks_succeeded...: 100.00% 174324 out of 174324
```
