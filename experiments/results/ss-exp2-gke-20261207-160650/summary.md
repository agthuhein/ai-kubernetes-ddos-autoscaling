# SeatSurge Exp 2 - Naive HPA under attack (no defence)

```
experiment: SeatSurge Exp 2 - Naive HPA under attack (no defence)
target: event-service pods
hpa: naive   target: 200 req/s per pod   block_attack: false   noise_fp: 0   noise_fn: 0
legit:  ss-users.js RATE=100 HOLD=720
attack: ss-attack-flood.js RATE=800 RAMP=180 DURATION=300 (starts 60s after legit)
started: Mon  7 Dec 2026 16:06:50 CET
```

## Scaling (event-service)
```
max_replicas=4
time_to_max_s=249   (from legit start)
time_to_max_after_attack_s=187
pod_minutes=27.4
extra_pod_minutes=16.4   (pods above 1)
```

## Events
```
+   0s  legit traffic start (RATE=100 HOLD=720)
+  62s  attack start (RATE=800 RAMP=180 DURATION=300)
+ 381s  attack finished
+ 733s  legit traffic finished
+ 744s  run end
```

## Legit users DURING the attack (319 s window)
```
requests=32523.4   failed=48.1
worst P95=8692.2 ms   worst P99=8858.3 ms   (worst moment during the attack, k6 via Prometheus)
requests labelled "attack" by the detector: 154727.2
```

## Detector mistakes (whole run)
```
legit requests wrongly blocked (403, false positives): 0.0
attack requests let through to the app (not 403):     154039.4
```

## Legit users (k6, whole 12 min run)
```
http_req_duration..............: avg=550.28ms p(50)=8.52ms p(90)=2.01s p(95)=5.22s p(99)=6.62s max=8.89s
http_req_failed................: 0.32%  242 out of 73516
http_reqs......................: 73516  102.105168/s
dropped_iterations.............: 271    0.376387/s
checks_succeeded...: 99.67% 73274 out of 73516
```

## Attack (k6)
```
http_req_duration..............: avg=1.72s p(50)=46.28ms p(90)=5.89s p(95)=6.32s p(99)=7.08s max=9.15s
http_req_failed................: 0.13%  207 out of 152787
http_reqs......................: 152787 498.760948/s
dropped_iterations.............: 15209  49.648565/s
```
