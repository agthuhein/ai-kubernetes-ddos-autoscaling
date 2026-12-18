# SeatSurge Exp 1 - Baseline (legit traffic only)

```
experiment: SeatSurge Exp 1 - Baseline (legit traffic only)
target: event-service pods
hpa: naive   target: 200 req/s per pod   block_attack: false   noise_fp: 0   noise_fn: 0
legit:  BASE=100 RATE=600 RAMP_UP=120 HOLD=180 RAMP_DOWN=60
attack: none
started: Sun  6 Dec 2026 23:55:48 CET
```

## Scaling (event-service)
```
max_replicas=3
time_to_max_s=114   (from traffic start)
pod_minutes=19.1
extra_pod_minutes=11.4   (pods above 1)
```

## Events
```
+   0s  legit traffic start (BASE=100 RATE=600 RAMP_UP=120 HOLD=180 RAMP_DOWN=60)
+ 366s  legit traffic finished
+ 522s  run end
```

## Legit users (k6, all endpoints)
```
http_req_duration..............: avg=152.22ms p(50)=7.57ms p(90)=258.79ms p(95)=1.42s p(99)=2.39s max=4.19s
http_req_failed................: 0.02%  46 out of 174658
http_reqs......................: 174658 485.157104/s
dropped_iterations.............: 413    1.147213/s
checks_succeeded...: 99.97% 174612 out of 174658
```
