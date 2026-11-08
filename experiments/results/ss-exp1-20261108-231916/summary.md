# SeatSurge Exp 1 - Baseline (legit traffic only)

```
experiment: SeatSurge Exp 1 - Baseline (legit traffic only)
target: event-service pods
hpa: naive   target: 200 req/s per pod   block_attack: false   noise_fp: 0   noise_fn: 0
legit:  BASE=100 RATE=600 RAMP_UP=120 HOLD=180 RAMP_DOWN=60
attack: none
started: Sun Nov  8 23:19:16 CET 2026
```

## Scaling (event-service)
```
max_replicas=3
time_to_max_s=112   (from traffic start)
pod_minutes=21.2
extra_pod_minutes=12.8   (pods above 1)
```

## Events
```
+   0s  legit traffic start (BASE=100 RATE=600 RAMP_UP=120 HOLD=180 RAMP_DOWN=60)
+ 366s  legit traffic finished
+ 517s  run end
```

## Legit users (k6, all endpoints)
```
http_req_duration..............: avg=11.16ms p(50)=3.03ms p(90)=9.49ms  p(95)=23.16ms p(99)=216.23ms max=1.64s
http_req_failed................: 0.00%  0 out of 173961
http_reqs......................: 173961 483.117955/s
dropped_iterations.............: 714    1.982894/s
checks_succeeded...: 100.00% 173961 out of 173961
```
