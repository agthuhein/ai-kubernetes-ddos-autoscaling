# SeatSurge Exp 1 - Baseline (legit traffic only)

```
experiment: SeatSurge Exp 1 - Baseline (legit traffic only)
target: event-service pods
hpa: naive   target: 300 req/s per pod   block_attack: false   noise_fp: 0   noise_fn: 0
legit:  BASE=150 RATE=900 RAMP_UP=120 HOLD=180 RAMP_DOWN=60
attack: none
started: Sun Nov  8 19:39:03 CET 2026
```

## Scaling (event-service)
```
max_replicas=3
time_to_max_s=210   (from traffic start)
pod_minutes=15.2
extra_pod_minutes=8.2   (pods above 1)
```

## Events
```
+   0s  legit traffic start (BASE=150 RATE=900 RAMP_UP=120 HOLD=180 RAMP_DOWN=60)
+ 385s  legit traffic finished
+ 445s  run end
```

## Legit users (k6, all endpoints)
```
http_req_duration..............: avg=1.65s p(50)=499ms    p(90)=4.68s p(95)=6.3s  p(99)=9.98s max=11.45s
http_req_failed................: 7.63%  12343 out of 161599
http_reqs......................: 161599 439.415174/s
dropped_iterations.............: 98485  267.79747/s
checks_succeeded...: 92.36% 149256 out of 161599
```
