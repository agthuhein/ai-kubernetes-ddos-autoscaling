# SeatSurge Exp 1 - Baseline (legit traffic only)

```
experiment: SeatSurge Exp 1 - Baseline (legit traffic only)
target: event-service pods
hpa: naive   target: 200 req/s per pod   block_attack: false   noise_fp: 0   noise_fn: 0
legit:  BASE=100 RATE=600 RAMP_UP=120 HOLD=180 RAMP_DOWN=60
attack: none
started: Sun  6 Dec 2026 22:38:16 CET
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
+ 374s  legit traffic finished
+ 530s  run end
```

## Legit users (k6, all endpoints)
```
http_req_duration..............: avg=1.05s p(50)=112.12ms p(90)=4.06s p(95)=4.94s p(99)=6.05s max=7.41s
http_req_failed................: 0.25%  428 out of 170998
http_reqs......................: 170998 474.988664/s
dropped_iterations.............: 4323   12.008187/s
checks_succeeded...: 99.74% 170570 out of 170998
```
