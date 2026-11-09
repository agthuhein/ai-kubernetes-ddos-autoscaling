# SeatSurge Exp 4 - Imperfect detector (error rate 0.10)

```
experiment: SeatSurge Exp 4 - Imperfect detector (error rate 0.10)
target: event-service pods
hpa: legit   target: 200 req/s per pod   block_attack: true   noise_fp: 0.10   noise_fn: 0.10
legit:  ss-users.js RATE=100 HOLD=720
attack: ss-attack-flood.js RATE=800 RAMP=180 DURATION=300 (starts 60s after legit)
started: Mon Nov  9 11:45:13 CET 2026
```

## Scaling (event-service)
```
max_replicas=1
time_to_max_s=n/a   (never scaled)
pod_minutes=12.2
extra_pod_minutes=0.0   (pods above 1)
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
requests=31057.1   failed=3081.6
worst P95=79.1 ms   worst P99=81.8 ms   (worst moment during the attack, k6 via Prometheus)
requests labelled "attack" by the detector: 155399.5
```

## Detector mistakes (whole run)
```
legit requests wrongly blocked (403, false positives): 7319.0
attack requests let through to the app (not 403):     17082.1
```

## Legit users (k6, whole 12 min run)
```
http_req_duration..............: avg=2.2ms  p(50)=2.35ms p(90)=3.65ms p(95)=4.31ms p(99)=7.67ms max=82.55ms
http_req_failed................: 9.98%  7324 out of 73321
http_reqs......................: 73321  101.827424/s
checks_succeeded...: 90.01% 65997 out of 73321
```

## Attack (k6)
```
http_req_duration..............: avg=358.14µs p(50)=108.79µs p(90)=717.04µs p(95)=2.52ms p(99)=3.57ms max=55.19ms
http_req_failed................: 89.91% 151054 out of 167995
http_reqs......................: 167995 559.979664/s
```
