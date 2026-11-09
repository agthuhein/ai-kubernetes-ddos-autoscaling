# SeatSurge Exp 4 - Imperfect detector (error rate 0.05)

```
experiment: SeatSurge Exp 4 - Imperfect detector (error rate 0.05)
target: event-service pods
hpa: legit   target: 200 req/s per pod   block_attack: true   noise_fp: 0.05   noise_fn: 0.05
legit:  ss-users.js RATE=100 HOLD=720
attack: ss-attack-flood.js RATE=800 RAMP=180 DURATION=300 (starts 60s after legit)
started: Mon Nov  9 11:31:15 CET 2026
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
+ 365s  attack finished
+ 731s  legit traffic finished
+ 741s  run end
```

## Legit users DURING the attack (305 s window)
```
requests=31088.8   failed=1540.1
worst P95=73.8 ms   worst P99=79.2 ms   (worst moment during the attack, k6 via Prometheus)
requests labelled "attack" by the detector: 163300.8
```

## Detector mistakes (whole run)
```
legit requests wrongly blocked (403, false positives): 3609.3
attack requests let through to the app (not 403):     8412.9
```

## Legit users (k6, whole 12 min run)
```
http_req_duration..............: avg=2.31ms p(50)=2.42ms p(90)=3.66ms p(95)=4.39ms p(99)=8.31ms max=98.81ms 
http_req_failed................: 4.91%  3611 out of 73409
http_reqs......................: 73409  101.956414/s
checks_succeeded...: 95.08% 69798 out of 73409
```

## Attack (k6)
```
http_req_duration..............: avg=250.29µs p(50)=106.12µs p(90)=207.08µs p(95)=760.27µs p(99)=3.13ms max=54.14ms
http_req_failed................: 95.03% 159653 out of 167996
http_reqs......................: 167996 559.984492/s
```
