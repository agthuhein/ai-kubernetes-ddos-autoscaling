# SeatSurge Exp 1 - Baseline (legit traffic only)

```
experiment: SeatSurge Exp 1 - Baseline (legit traffic only)
target: event-service pods
hpa: naive   target: 300 req/s per pod   block_attack: false   noise_fp: 0   noise_fn: 0
legit:  BASE=150 RATE=900 RAMP_UP=120 HOLD=180 RAMP_DOWN=60
attack: none
started: Sun Nov  8 19:02:32 CET 2026
```

## Scaling (event-service)
```
max_replicas=2
time_to_max_s=57   (from traffic start)
pod_minutes=14.5
extra_pod_minutes=6.7   (pods above 1)
```

## Events
```
+   0s  legit traffic start (BASE=150 RATE=900 RAMP_UP=120 HOLD=180 RAMP_DOWN=60)
+ 373s  legit traffic finished
+ 484s  run end
```

## Legit users (k6, all endpoints)
```
http_req_duration..............: avg=1.77s p(50)=950.64ms p(90)=5.22s p(95)=7.14s p(99)=10s   max=11.13s
http_req_failed................: 15.08% 22362 out of 148255
http_reqs......................: 148255 411.778656/s
dropped_iterations.............: 111413 309.449903/s
checks_succeeded...: 84.91% 125893 out of 148255
```
