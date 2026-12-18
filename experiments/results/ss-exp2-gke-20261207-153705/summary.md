# SeatSurge Exp 2 - Naive HPA under attack (no defence)

```
experiment: SeatSurge Exp 2 - Naive HPA under attack (no defence)
target: event-service pods
hpa: naive   target: 200 req/s per pod   block_attack: false   noise_fp: 0   noise_fn: 0
legit:  ss-users.js RATE=100 HOLD=720
attack: ss-attack-flood.js RATE=800 RAMP=180 DURATION=300 (starts 60s after legit)
started: Mon  7 Dec 2026 15:37:05 CET
```

## Scaling (event-service)
```
max_replicas=5
time_to_max_s=282   (from legit start)
time_to_max_after_attack_s=220
pod_minutes=32.8
extra_pod_minutes=21.8   (pods above 1)
```

## Events
```
+   0s  legit traffic start (RATE=100 HOLD=720)
+  62s  attack start (RATE=800 RAMP=180 DURATION=300)
+ 380s  attack finished
+ 731s  legit traffic finished
+ 742s  run end
```

## Legit users DURING the attack (318 s window)
```
requests=32428.6   failed=21.1
worst P95=8432.3 ms   worst P99=8433.3 ms   (worst moment during the attack, k6 via Prometheus)
requests labelled "attack" by the detector: 159262.8
```

## Detector mistakes (whole run)
```
legit requests wrongly blocked (403, false positives): 0.0
attack requests let through to the app (not 403):     158844.3
```

## Legit users (k6, whole 12 min run)
```
http_req_duration..............: avg=527.2ms  p(50)=7.84ms p(90)=2s p(95)=4.33s p(99)=6s    max=8.55s
http_req_failed................: 0.35%  258 out of 73506
http_reqs......................: 73506  102.090228/s
dropped_iterations.............: 275    0.381939/s
checks_succeeded...: 99.64% 73248 out of 73506
```

## Attack (k6)
```
http_req_duration..............: avg=1.51s p(50)=73.46ms p(90)=5.1s p(95)=5.75s p(99)=6.55s max=8.83s
http_req_failed................: 0.06%  108 out of 157533
http_reqs......................: 157533 520.70036/s
dropped_iterations.............: 10463  34.583788/s
```
