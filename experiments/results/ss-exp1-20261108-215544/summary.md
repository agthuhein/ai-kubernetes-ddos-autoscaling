# SeatSurge Exp 1 - Baseline (legit traffic only)

```
experiment: SeatSurge Exp 1 - Baseline (legit traffic only)
target: event-service pods
hpa: naive   target: 200 req/s per pod   block_attack: false   noise_fp: 0   noise_fn: 0
legit:  BASE=100 RATE=600 RAMP_UP=120 HOLD=180 RAMP_DOWN=60
attack: none
started: Sun Nov  8 21:55:44 CET 2026
```

## Scaling (event-service)
```
max_replicas=3
time_to_max_s=114   (from traffic start)
pod_minutes=21.2
extra_pod_minutes=12.8   (pods above 1)
```

## Events
```
+   0s  legit traffic start (BASE=100 RATE=600 RAMP_UP=120 HOLD=180 RAMP_DOWN=60)
+ 367s  legit traffic finished
+ 518s  run end
```

## Legit users (k6, all endpoints)
```
http_req_duration..............: avg=13.51ms p(50)=2.9ms  p(90)=9.12ms p(95)=33.57ms p(99)=275.02ms max=2.17s
http_req_failed................: 0.00%  0 out of 173842
http_reqs......................: 173842 482.879479/s
dropped_iterations.............: 830    2.305484/s
checks_succeeded...: 100.00% 173842 out of 173842
```
