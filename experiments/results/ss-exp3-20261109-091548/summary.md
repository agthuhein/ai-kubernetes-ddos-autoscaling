# SeatSurge Exp 3 - Perfect detector (block attack, scale on legit)

```
experiment: SeatSurge Exp 3 - Perfect detector (block attack, scale on legit)
target: event-service pods
hpa: legit   target: 200 req/s per pod   block_attack: true   noise_fp: 0   noise_fn: 0
legit:  ss-users.js RATE=100 HOLD=720
attack: ss-attack-flood.js RATE=800 RAMP=180 DURATION=300 (starts 60s after legit)
started: Mon Nov  9 09:15:48 CET 2026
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
requests=31082.6   failed=?
worst P95=95.3 ms   worst P99=101.5 ms   (worst moment during the attack, k6 via Prometheus)
requests labelled "attack" by the detector: 168452.1
```

## Legit users (k6, whole 12 min run)
```
http_req_duration..............: avg=2.36ms p(50)=2.51ms p(90)=3.63ms p(95)=4.26ms p(99)=7.27ms max=102.03ms
http_req_failed................: 0.00%  0 out of 73453
http_reqs......................: 73453  102.01345/s
checks_succeeded...: 100.00% 73453 out of 73453
```

## Attack (k6)
```
http_req_duration....: avg=131.77µs p(50)=103.54µs p(90)=153.08µs p(95)=194.04µs p(99)=442.96µs max=27.57ms
http_req_failed......: 100.00% 167998 out of 167998
http_reqs............: 167998  559.95366/s
```
