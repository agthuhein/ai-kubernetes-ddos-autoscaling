# SeatSurge Exp 4 - Imperfect detector (error rate 0.10)

```
experiment: SeatSurge Exp 4 - Imperfect detector (error rate 0.10)
target: event-service pods
hpa: legit   target: 200 req/s per pod   block_attack: true   noise_fp: 0.10   noise_fn: 0.10
legit:  ss-users.js RATE=100 HOLD=720
attack: ss-attack-flood.js RATE=800 RAMP=180 DURATION=300 (starts 60s after legit)
started: Mon Nov  9 09:59:12 CET 2026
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
+  60s  attack start (RATE=800 RAMP=180 DURATION=300)
+ 366s  attack finished
+ 731s  legit traffic finished
+ 741s  run end
```

## Legit users DURING the attack (306 s window)
```
requests=31196.1   failed=3124.2
worst P95=59.9 ms   worst P99=69.8 ms   (worst moment during the attack, k6 via Prometheus)
requests labelled "attack" by the detector: 156820.1
```

## Detector mistakes (whole run)
```
legit requests wrongly blocked (403, false positives): 7334.8
attack requests let through to the app (not 403):     17032.9
```

## Legit users (k6, whole 12 min run)
```
http_req_duration..............: avg=2.41ms p(50)=2.39ms p(90)=3.71ms p(95)=4.54ms p(99)=9.79ms  max=443.52ms
http_req_failed................: 9.98%  7329 out of 73376
http_reqs......................: 73376  101.904854/s
dropped_iterations.............: 6      0.008333/s
checks_succeeded...: 90.01% 66047 out of 73376
```

## Attack (k6)
```
http_req_duration..............: avg=470.81µs p(50)=110.95µs p(90)=757.4µs  p(95)=2.61ms p(99)=4.18ms  max=465.43ms
http_req_failed................: 89.94% 151106 out of 167997
http_reqs......................: 167997 559.979707/s
```
