# SeatSurge Exp 2 - Naive HPA under attack (no defence)

```
experiment: SeatSurge Exp 2 - Naive HPA under attack (no defence)
target: event-service pods
hpa: naive   target: 200 req/s per pod   block_attack: false   noise_fp: 0   noise_fn: 0
legit:  ss-users.js RATE=100 HOLD=720
attack: ss-attack-flood.js RATE=800 RAMP=180 DURATION=300 (starts 60s after legit)
started: Mon Nov  9 00:02:57 CET 2026
```

## Scaling (event-service)
```
max_replicas=5
time_to_max_s=266   (from legit start)
time_to_max_after_attack_s=205
pod_minutes=33.8
extra_pod_minutes=21.7   (pods above 1)
```

## Events
```
+   0s  legit traffic start (RATE=100 HOLD=720)
+  61s  attack start (RATE=800 RAMP=180 DURATION=300)
+ 378s  attack finished
+ 733s  legit traffic finished
+ 744s  run end
```

## Legit users DURING the attack (317 s window)
```
requests=32120.8   failed=381.0
worst P95=10037.3 ms   worst P99=10051.7 ms   (worst moment during the attack, k6 via Prometheus)
requests labelled "attack" by the detector: 158072.1
```

## Legit users (k6, whole 12 min run)
```
http_req_duration..............: avg=171.88ms p(50)=3.24ms p(90)=76.33ms p(95)=861.65ms p(99)=4.64s max=10.05s
http_req_failed................: 0.83%  614 out of 73304
http_reqs......................: 73304  101.810043/s
dropped_iterations.............: 457    0.634716/s
checks_succeeded...: 99.16% 72690 out of 73304
```

## Attack (k6)
```
http_req_duration..............: avg=460.07ms p(50)=4.61ms p(90)=1.27s p(95)=2.95s p(99)=7.78s max=10.17s
http_req_failed................: 1.57%  2439 out of 154605
http_reqs......................: 154605 507.942148/s
dropped_iterations.............: 13394  44.004897/s
```
