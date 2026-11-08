# SeatSurge Exp 2 - Naive HPA under attack (no defence)

```
experiment: SeatSurge Exp 2 - Naive HPA under attack (no defence)
target: event-service pods
hpa: naive   target: 200 req/s per pod   block_attack: false   noise_fp: 0   noise_fn: 0
legit:  ss-users.js RATE=100 HOLD=720
attack: ss-attack-flood.js RATE=800 RAMP=180 DURATION=300 (starts 60s after legit)
started: Sun Nov  8 22:39:43 CET 2026
```

## Scaling (event-service)
```
max_replicas=4
time_to_max_s=219   (from legit start)
time_to_max_after_attack_s=159
pod_minutes=26.2
extra_pod_minutes=14.0   (pods above 1)
```

## Events
```
+   0s  legit traffic start (RATE=100 HOLD=720)
+  60s  attack start (RATE=800 RAMP=180 DURATION=300)
+ 388s  attack finished
+ 733s  legit traffic finished
+ 744s  run end
```

## Legit users DURING the attack (328 s window)
```
requests=32460.7   failed=8121.2
worst P95=5969.9 ms   worst P99=6302.0 ms   (worst moment during the attack, k6 via Prometheus)
requests labelled "attack" by the detector: 88754.8
```

## Legit users (k6, whole 12 min run)
```
http_req_duration..............: avg=134.7ms p(50)=3.05ms p(90)=77.14ms p(95)=694.01ms p(99)=3.35s max=6.38s 
http_req_failed................: 11.06% 8094 out of 73119
http_reqs......................: 73119  101.548436/s
dropped_iterations.............: 1051   1.45964/s
checks_succeeded...: 88.93% 65025 out of 73119
```

## Attack (k6)
```
http_req_duration..............: avg=436.88ms p(50)=4.29ms  p(90)=1.91s p(95)=3.34s p(99)=4.51s  max=7.6s  
http_req_failed................: 19.92% 21763 out of 109203
http_reqs......................: 109203 354.487508/s
dropped_iterations.............: 58790  190.840184/s
```
