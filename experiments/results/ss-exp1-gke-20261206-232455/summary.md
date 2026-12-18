# SeatSurge Exp 1 - Baseline (legit traffic only)

```
experiment: SeatSurge Exp 1 - Baseline (legit traffic only)
target: event-service pods
hpa: naive   target: 200 req/s per pod   block_attack: false   noise_fp: 0   noise_fn: 0
legit:  BASE=100 RATE=600 RAMP_UP=120 HOLD=180 RAMP_DOWN=60
attack: none
started: Sun  6 Dec 2026 23:24:55 CET
```

## Scaling (event-service)
```
max_replicas=3
time_to_max_s=113   (from traffic start)
pod_minutes=19.1
extra_pod_minutes=11.4   (pods above 1)
```

## Events
```
+   0s  legit traffic start (BASE=100 RATE=600 RAMP_UP=120 HOLD=180 RAMP_DOWN=60)
+ 376s  legit traffic finished
+ 521s  run end
```

## Legit users (k6, all endpoints)
```
http_req_duration..............: avg=125.42ms p(50)=7.73ms p(90)=69.38ms p(95)=1.1s  p(99)=2.35s max=4.34s
http_req_failed................: 0.02%  46 out of 174541
http_reqs......................: 174541 484.831288/s
dropped_iterations.............: 464    1.288876/s
checks_succeeded...: 99.97% 174495 out of 174541
```
