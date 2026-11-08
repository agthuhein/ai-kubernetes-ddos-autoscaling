# SeatSurge Exp 2 - Naive HPA under attack (no defence)

```
experiment: SeatSurge Exp 2 - Naive HPA under attack (no defence)
target: event-service pods
hpa: naive   target: 200 req/s per pod   block_attack: false   noise_fp: 0   noise_fn: 0
legit:  ss-users.js RATE=100 HOLD=720
attack: ss-attack-flood.js RATE=800 RAMP=180 DURATION=300 (starts 60s after legit)
started: Sun Nov  8 23:30:31 CET 2026
```

## Scaling (event-service)
```
max_replicas=4
time_to_max_s=220   (from legit start)
time_to_max_after_attack_s=160
pod_minutes=27.2
extra_pod_minutes=15.2   (pods above 1)
```

## Events
```
+   0s  legit traffic start (RATE=100 HOLD=720)
+  60s  attack start (RATE=800 RAMP=180 DURATION=300)
+ 382s  attack finished
+ 726s  legit traffic finished
+ 737s  run end
```

## Legit users DURING the attack (322 s window)
```
requests=32148.3   failed=2242.9
worst P95=10074.0 ms   worst P99=10223.1 ms   (worst moment during the attack, k6 via Prometheus)
requests labelled "attack" by the detector: 115550.8
```

## Legit users (k6, whole 12 min run)
```
http_req_duration..............: avg=659.26ms p(50)=3.34ms p(90)=2s       p(95)=5.29s p(99)=10s   max=10.32s
http_req_failed................: 3.28%  2396 out of 72965
http_reqs......................: 72965  101.337997/s
dropped_iterations.............: 1030   1.430523/s
checks_succeeded...: 96.71% 70569 out of 72965
```

## Attack (k6)
```
http_req_duration..............: avg=1.61s p(50)=86.66ms p(90)=6.04s p(95)=9.99s p(99)=10.02s max=11.26s
http_req_failed................: 7.76%  8953 out of 115322
http_reqs......................: 115322 371.964822/s
dropped_iterations.............: 52678  169.910016/s
```
