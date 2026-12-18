# SeatSurge Exp 1 - Baseline (legit traffic only)

```
experiment: SeatSurge Exp 1 - Baseline (legit traffic only)
target: event-service pods
hpa: naive   target: 200 req/s per pod   block_attack: false   noise_fp: 0   noise_fn: 0
legit:  BASE=100 RATE=600 RAMP_UP=120 HOLD=180 RAMP_DOWN=60
attack: none
started: Sun  6 Dec 2026 23:44:56 CET
```

## Scaling (event-service)
```
max_replicas=3
time_to_max_s=113   (from traffic start)
pod_minutes=19.6
extra_pod_minutes=11.8   (pods above 1)
```

## Events
```
+   0s  legit traffic start (BASE=100 RATE=600 RAMP_UP=120 HOLD=180 RAMP_DOWN=60)
+ 376s  legit traffic finished
+ 532s  run end
```

## Legit users (k6, all endpoints)
```
http_req_duration..............: avg=166.67ms p(50)=7.26ms p(90)=61.16ms p(95)=1.68s p(99)=2.74s max=4.89s
http_req_failed................: 0.02%  36 out of 174546
http_reqs......................: 174546 484.84627/s
dropped_iterations.............: 640    1.777764/s
checks_succeeded...: 99.97% 174510 out of 174546
```
