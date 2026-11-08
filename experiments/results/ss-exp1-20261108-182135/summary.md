# SeatSurge Exp 1 - Baseline (legit traffic only)

```
experiment: SeatSurge Exp 1 - Baseline (legit traffic only)
target: event-service pods
hpa: naive   target: 300 req/s per pod   block_attack: false   noise_fp: 0   noise_fn: 0
legit:  BASE=150 RATE=1200 RAMP_UP=120 HOLD=180 RAMP_DOWN=60
attack: none
started: Sun Nov  8 18:21:35 CET 2026
```

## Scaling (event-service)
```
max_replicas=3
time_to_max_s=315   (from traffic start)
pod_minutes=17.3
extra_pod_minutes=9.0   (pods above 1)
```

## Events
```
+   0s  legit traffic start (BASE=150 RATE=1200 RAMP_UP=120 HOLD=180 RAMP_DOWN=60)
+ 371s  legit traffic finished
+ 512s  run end
```

## Legit users (k6, all endpoints)
```
http_req_duration..............: avg=1.45s p(50)=548.61ms p(90)=4.23s p(95)=5.37s p(99)=8.41s max=10.05s
http_req_failed................: 2.21%  4109 out of 185442
http_reqs......................: 185442 514.671908/s
dropped_iterations.............: 156322 433.85286/s
checks_succeeded...: 97.78% 181333 out of 185442
```
