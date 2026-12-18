# SeatSurge Exp 2 - Naive HPA under attack (no defence)

```
experiment: SeatSurge Exp 2 - Naive HPA under attack (no defence)
target: event-service pods
hpa: naive   target: 200 req/s per pod   block_attack: false   noise_fp: 0   noise_fn: 0
legit:  ss-users.js RATE=100 HOLD=720
attack: ss-attack-flood.js RATE=800 RAMP=180 DURATION=300 (starts 60s after legit)
started: Mon  7 Dec 2026 15:51:36 CET
```

## Scaling (event-service)
```
max_replicas=5
time_to_max_s=282   (from legit start)
time_to_max_after_attack_s=220
pod_minutes=33.4
extra_pod_minutes=22.4   (pods above 1)
```

## Events
```
+   0s  legit traffic start (RATE=100 HOLD=720)
+  62s  attack start (RATE=800 RAMP=180 DURATION=300)
+ 379s  attack finished
+ 731s  legit traffic finished
+ 742s  run end
```

## Legit users DURING the attack (317 s window)
```
requests=32338.0   failed=26.8
worst P95=7468.1 ms   worst P99=8242.5 ms   (worst moment during the attack, k6 via Prometheus)
requests labelled "attack" by the detector: 164665.1
```

## Detector mistakes (whole run)
```
legit requests wrongly blocked (403, false positives): 0.0
attack requests let through to the app (not 403):     162372.4
```

## Legit users (k6, whole 12 min run)
```
http_req_duration..............: avg=469.4ms  p(50)=7.59ms p(90)=2s p(95)=3.67s p(99)=5.54s max=8.43s
http_req_failed................: 0.37%  272 out of 73436
http_reqs......................: 73436  101.993785/s
dropped_iterations.............: 258    0.358331/s
checks_succeeded...: 99.62% 73164 out of 73436
```

## Attack (k6)
```
http_req_duration..............: avg=1.33s p(50)=73.15ms p(90)=4.58s p(95)=5.33s p(99)=6.31s max=8.5s 
http_req_failed................: 0.11%  193 out of 161029
http_reqs......................: 161029 531.543098/s
dropped_iterations.............: 6966   22.994176/s
```
