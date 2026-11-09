# SeatSurge Exp 4 - Imperfect detector (error rate 0.20)

```
experiment: SeatSurge Exp 4 - Imperfect detector (error rate 0.20)
target: event-service pods
hpa: legit   target: 200 req/s per pod   block_attack: true   noise_fp: 0.20   noise_fn: 0.20
legit:  ss-users.js RATE=100 HOLD=720
attack: ss-attack-flood.js RATE=800 RAMP=180 DURATION=300 (starts 60s after legit)
started: Mon Nov  9 11:59:10 CET 2026
```

## Scaling (event-service)
```
max_replicas=2
time_to_max_s=249   (from legit start)
time_to_max_after_attack_s=189
pod_minutes=16.1
extra_pod_minutes=3.9   (pods above 1)
```

## Events
```
+   0s  legit traffic start (RATE=100 HOLD=720)
+  60s  attack start (RATE=800 RAMP=180 DURATION=300)
+ 366s  attack finished
+ 731s  legit traffic finished
+ 741s  run end
```

## Legit users DURING the attack (306 s window)
```
requests=31111.7   failed=6219.0
worst P95=70.9 ms   worst P99=78.5 ms   (worst moment during the attack, k6 via Prometheus)
requests labelled "attack" by the detector: 142950.1
```

## Detector mistakes (whole run)
```
legit requests wrongly blocked (403, false positives): 14665.9
attack requests let through to the app (not 403):     33889.0
```

## Legit users (k6, whole 12 min run)
```
http_req_duration..............: avg=2.7ms  p(50)=2.14ms p(90)=4.34ms p(95)=5.51ms p(99)=13.39ms max=2s      
http_req_failed................: 20.03% 14665 out of 73203
http_reqs......................: 73203  101.668736/s
checks_succeeded...: 79.96% 58538 out of 73203
```

## Attack (k6)
```
http_req_duration..............: avg=641.57µs p(50)=117.5µs  p(90)=2.6ms  p(95)=3.13ms p(99)=4.99ms max=120.64ms
http_req_failed................: 79.99% 134390 out of 167999
http_reqs......................: 167999 559.987197/s
```
