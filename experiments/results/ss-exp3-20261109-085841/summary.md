# SeatSurge Exp 3 - Perfect detector (block attack, scale on legit)

```
experiment: SeatSurge Exp 3 - Perfect detector (block attack, scale on legit)
target: event-service pods
hpa: legit   target: 200 req/s per pod   block_attack: true   noise_fp: 0   noise_fn: 0
legit:  ss-users.js RATE=100 HOLD=720
attack: ss-attack-flood.js RATE=800 RAMP=180 DURATION=300 (starts 60s after legit)
started: Mon Nov  9 08:58:41 CET 2026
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
requests=31155.8   failed=?
worst P95=110.1 ms   worst P99=110.4 ms   (worst moment during the attack, k6 via Prometheus)
requests labelled "attack" by the detector: 168054.4
```

## Legit users (k6, whole 12 min run)
```
http_req_duration..............: avg=2.48ms p(50)=2.55ms p(90)=3.81ms p(95)=4.55ms p(99)=8.01ms  max=110.47ms
http_req_failed................: 0.00%  0 out of 73491
http_reqs......................: 73491  102.068854/s
checks_succeeded...: 100.00% 73491 out of 73491
```

## Attack (k6)
```
http_req_duration....: avg=144.29µs p(50)=103.62µs p(90)=158.37µs p(95)=203.25µs p(99)=457.54µs max=69.64ms
http_req_failed......: 100.00% 167999 out of 167999
http_reqs............: 167999  559.986101/s
```
