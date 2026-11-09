# SeatSurge Exp 4 - Imperfect detector (error rate 0.20)

```
experiment: SeatSurge Exp 4 - Imperfect detector (error rate 0.20)
target: event-service pods
hpa: legit   target: 200 req/s per pod   block_attack: true   noise_fp: 0.20   noise_fn: 0.20
legit:  ss-users.js RATE=100 HOLD=720
attack: ss-attack-flood.js RATE=800 RAMP=180 DURATION=300 (starts 60s after legit)
started: Mon Nov  9 10:13:11 CET 2026
```

## Scaling (event-service)
```
max_replicas=2
time_to_max_s=250   (from legit start)
time_to_max_after_attack_s=190
pod_minutes=16.1
extra_pod_minutes=3.9   (pods above 1)
```

## Events
```
+   0s  legit traffic start (RATE=100 HOLD=720)
+  60s  attack start (RATE=800 RAMP=180 DURATION=300)
+ 366s  attack finished
+ 731s  legit traffic finished
+ 742s  run end
```

## Legit users DURING the attack (306 s window)
```
requests=31120.2   failed=6211.6
worst P95=103.3 ms   worst P99=121.0 ms   (worst moment during the attack, k6 via Prometheus)
requests labelled "attack" by the detector: 143302.6
```

## Detector mistakes (whole run)
```
legit requests wrongly blocked (403, false positives): 14551.2
attack requests let through to the app (not 403):     33862.7
```

## Legit users (k6, whole 12 min run)
```
http_req_duration..............: avg=6.9ms  p(50)=1.91ms p(90)=3.89ms p(95)=4.82ms p(99)=11.9ms  max=2s
http_req_failed................: 19.96% 14617 out of 73216
http_reqs......................: 73216  101.68615/s
dropped_iterations.............: 50     0.069443/s
checks_succeeded...: 80.03% 58599 out of 73216
```

## Attack (k6)
```
http_req_duration..............: avg=702.27µs p(50)=120.12µs p(90)=2.65ms p(95)=3.22ms p(99)=5.23ms  max=226.23ms
http_req_failed................: 80.00% 134413 out of 167996
http_reqs......................: 167996 559.972566/s
```
