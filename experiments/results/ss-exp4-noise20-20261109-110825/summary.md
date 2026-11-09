# SeatSurge Exp 4 - Imperfect detector (error rate 0.20)

```
experiment: SeatSurge Exp 4 - Imperfect detector (error rate 0.20)
target: event-service pods
hpa: legit   target: 200 req/s per pod   block_attack: true   noise_fp: 0.20   noise_fn: 0.20
legit:  ss-users.js RATE=100 HOLD=720
attack: ss-attack-flood.js RATE=800 RAMP=180 DURATION=300 (starts 60s after legit)
started: Mon Nov  9 11:08:25 CET 2026
```

## Scaling (event-service)
```
max_replicas=2
time_to_max_s=250   (from legit start)
time_to_max_after_attack_s=189
pod_minutes=15.8
extra_pod_minutes=3.7   (pods above 1)
```

## Events
```
+   0s  legit traffic start (RATE=100 HOLD=720)
+  61s  attack start (RATE=800 RAMP=180 DURATION=300)
+ 366s  attack finished
+ 731s  legit traffic finished
+ 741s  run end
```

## Legit users DURING the attack (305 s window)
```
requests=30968.4   failed=6223.5
worst P95=68.7 ms   worst P99=75.9 ms   (worst moment during the attack, k6 via Prometheus)
requests labelled "attack" by the detector: 142912.9
```

## Detector mistakes (whole run)
```
legit requests wrongly blocked (403, false positives): 14677.8
attack requests let through to the app (not 403):     33835.5
```

## Legit users (k6, whole 12 min run)
```
http_req_duration..............: avg=5.19ms p(50)=1.82ms p(90)=3.82ms p(95)=4.55ms p(99)=9.42ms  max=2s
http_req_failed................: 20.13% 14738 out of 73194
http_reqs......................: 73194  101.657298/s
dropped_iterations.............: 44     0.06111/s
checks_succeeded...: 79.86% 58456 out of 73194
```

## Attack (k6)
```
http_req_duration..............: avg=617.4µs p(50)=116.58µs p(90)=2.58ms p(95)=3.13ms p(99)=4.73ms max=59.52ms
http_req_failed................: 80.02% 134443 out of 167998
http_reqs......................: 167998 559.987774/s
```
