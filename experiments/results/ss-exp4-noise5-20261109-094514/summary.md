# SeatSurge Exp 4 - Imperfect detector (error rate 0.05)

```
experiment: SeatSurge Exp 4 - Imperfect detector (error rate 0.05)
target: event-service pods
hpa: legit   target: 200 req/s per pod   block_attack: true   noise_fp: 0.05   noise_fn: 0.05
legit:  ss-users.js RATE=100 HOLD=720
attack: ss-attack-flood.js RATE=800 RAMP=180 DURATION=300 (starts 60s after legit)
started: Mon Nov  9 09:45:14 CET 2026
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
requests=31146.5   failed=1508.2
worst P95=92.4 ms   worst P99=98.6 ms   (worst moment during the attack, k6 via Prometheus)
requests labelled "attack" by the detector: 163665.6
```

## Detector mistakes (whole run)
```
legit requests wrongly blocked (403, false positives): 3602.5
attack requests let through to the app (not 403):     8556.9
```

## Legit users (k6, whole 12 min run)
```
http_req_duration..............: avg=2.31ms p(50)=2.42ms p(90)=3.59ms p(95)=4.23ms p(99)=7.39ms max=220.4ms
http_req_failed................: 4.90%  3598 out of 73395
http_reqs......................: 73395  101.935723/s
checks_succeeded...: 95.09% 69797 out of 73395
```

## Attack (k6)
```
http_req_duration..............: avg=260.27µs p(50)=106.58µs p(90)=205.41µs p(95)=758µs    p(99)=3.12ms max=205.3ms 
http_req_failed................: 94.94% 159513 out of 167998
http_reqs......................: 167998 559.982791/s
```
