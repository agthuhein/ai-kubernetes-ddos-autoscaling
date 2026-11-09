# SeatSurge Exp 3 - Perfect detector (block attack, scale on legit)

```
experiment: SeatSurge Exp 3 - Perfect detector (block attack, scale on legit)
target: event-service pods
hpa: legit   target: 200 req/s per pod   block_attack: true   noise_fp: 0   noise_fn: 0
legit:  ss-users.js RATE=100 HOLD=720
attack: ss-attack-flood.js RATE=800 RAMP=180 DURATION=300 (starts 60s after legit)
started: Mon Nov  9 09:30:25 CET 2026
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
+ 730s  legit traffic finished
+ 740s  run end
```

## Legit users DURING the attack (305 s window)
```
requests=31101.7   failed=?
worst P95=62.7 ms   worst P99=80.2 ms   (worst moment during the attack, k6 via Prometheus)
requests labelled "attack" by the detector: 168544.2
```

## Legit users (k6, whole 12 min run)
```
http_req_duration..............: avg=2.57ms p(50)=2.52ms p(90)=3.71ms p(95)=4.45ms p(99)=9.15ms  max=263.22ms
http_req_failed................: 0.00%  0 out of 73482
http_reqs......................: 73482  102.056741/s
checks_succeeded...: 100.00% 73482 out of 73482
```

## Attack (k6)
```
http_req_duration....: avg=210.73µs p(50)=106.37µs p(90)=175.04µs p(95)=245.66µs p(99)=1.1ms max=145.8ms 
http_req_failed......: 100.00% 167996 out of 167996
http_reqs............: 167996  559.973539/s
```
