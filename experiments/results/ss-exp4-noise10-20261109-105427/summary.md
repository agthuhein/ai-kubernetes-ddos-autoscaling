# SeatSurge Exp 4 - Imperfect detector (error rate 0.10)

```
experiment: SeatSurge Exp 4 - Imperfect detector (error rate 0.10)
target: event-service pods
hpa: legit   target: 200 req/s per pod   block_attack: true   noise_fp: 0.10   noise_fn: 0.10
legit:  ss-users.js RATE=100 HOLD=720
attack: ss-attack-flood.js RATE=800 RAMP=180 DURATION=300 (starts 60s after legit)
started: Mon Nov  9 10:54:27 CET 2026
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
requests=31155.0   failed=3105.2
worst P95=186.8 ms   worst P99=206.1 ms   (worst moment during the attack, k6 via Prometheus)
requests labelled "attack" by the detector: 157184.0
```

## Detector mistakes (whole run)
```
legit requests wrongly blocked (403, false positives): 7391.7
attack requests let through to the app (not 403):     17037.9
```

## Legit users (k6, whole 12 min run)
```
http_req_duration..............: avg=2.76ms p(50)=2.5ms  p(90)=4.25ms p(95)=5.46ms p(99)=13.62ms max=475.45ms
http_req_failed................: 10.08% 7394 out of 73290
http_reqs......................: 73290  101.796025/s
dropped_iterations.............: 4      0.005556/s
checks_succeeded...: 89.91% 65896 out of 73290
```

## Attack (k6)
```
http_req_duration..............: avg=597.39µs p(50)=122.79µs p(90)=923.29µs p(95)=2.91ms p(99)=6.01ms max=443.33ms
http_req_failed................: 89.94% 151103 out of 167999
http_reqs......................: 167999 560.057213/s
```
