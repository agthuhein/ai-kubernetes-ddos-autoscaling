# SeatSurge Exp 3 - Perfect detector (block attack, scale on legit)

```
experiment: SeatSurge Exp 3 - Perfect detector (block attack, scale on legit)
target: event-service pods
hpa: legit   target: 200 req/s per pod   block_attack: true   noise_fp: 0   noise_fn: 0
legit:  ss-users.js RATE=100 HOLD=720
attack: ss-attack-flood.js RATE=800 RAMP=180 DURATION=300 (starts 60s after legit)
started: Mon Nov  9 08:24:13 CET 2026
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
+ 376s  attack finished
+ 731s  legit traffic finished
+ 741s  run end
```

## Legit users DURING the attack (316 s window)
```
requests=32226.7   failed=?
worst P95=71.2 ms   worst P99=72.7 ms   (worst moment during the attack, k6 via Prometheus)
requests labelled "attack" by the detector: 170379.2
```

## Legit users (k6, whole 12 min run)
```
http_req_duration..............: avg=2.67ms p(50)=2.63ms p(90)=4.17ms p(95)=5.31ms p(99)=9.69ms  max=93.33ms 
http_req_failed................: 0.00%  0 out of 73422
http_reqs......................: 73422  101.965288/s
checks_succeeded...: 100.00% 73422 out of 73422
```

## Attack (k6)
```
http_req_duration....: avg=134.96µs p(50)=104.41µs p(90)=163.29µs p(95)=210.83µs p(99)=446.04µs max=33.12ms
http_req_failed......: 100.00% 167999 out of 167999
http_reqs............: 167999  559.881895/s
```
