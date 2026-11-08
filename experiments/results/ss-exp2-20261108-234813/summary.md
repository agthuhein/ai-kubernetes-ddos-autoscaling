# SeatSurge Exp 2 - Naive HPA under attack (no defence)

```
experiment: SeatSurge Exp 2 - Naive HPA under attack (no defence)
target: event-service pods
hpa: naive   target: 200 req/s per pod   block_attack: false   noise_fp: 0   noise_fn: 0
legit:  ss-users.js RATE=100 HOLD=720
attack: ss-attack-flood.js RATE=800 RAMP=180 DURATION=300 (starts 60s after legit)
started: Sun Nov  8 23:48:13 CET 2026
```

## Scaling (event-service)
```
max_replicas=5
time_to_max_s=266   (from legit start)
time_to_max_after_attack_s=205
pod_minutes=37.7
extra_pod_minutes=25.5   (pods above 1)
```

## Events
```
+   0s  legit traffic start (RATE=100 HOLD=720)
+  61s  attack start (RATE=800 RAMP=180 DURATION=300)
+ 367s  attack finished
+ 733s  legit traffic finished
+ 743s  run end
```

## Legit users DURING the attack (306 s window)
```
requests=31150.2   failed=8.0
worst P95=3541.7 ms   worst P99=3549.9 ms   (worst moment during the attack, k6 via Prometheus)
requests labelled "attack" by the detector: 170047.1
```

## Legit users (k6, whole 12 min run)
```
http_req_duration..............: avg=49.61ms p(50)=3.39ms p(90)=35.25ms p(95)=215.18ms p(99)=1.31s    max=3.55s
http_req_failed................: 0.34%  250 out of 73351
http_reqs......................: 73351  101.877635/s
dropped_iterations.............: 124    0.172224/s
checks_succeeded...: 99.65% 73101 out of 73351
```

## Attack (k6)
```
http_req_duration..............: avg=120.34ms p(50)=5.33ms p(90)=361.98ms p(95)=690.19ms p(99)=1.61s max=3.65s
http_req_failed................: 0.04%  67 out of 166714
http_reqs......................: 166714 555.718574/s
dropped_iterations.............: 1283   4.276707/s
```
