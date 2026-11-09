# SeatSurge Exp 4 - Imperfect detector (error rate 0.05)

```
experiment: SeatSurge Exp 4 - Imperfect detector (error rate 0.05)
target: event-service pods
hpa: legit   target: 200 req/s per pod   block_attack: true   noise_fp: 0.05   noise_fn: 0.05
legit:  ss-users.js RATE=100 HOLD=720
attack: ss-attack-flood.js RATE=800 RAMP=180 DURATION=300 (starts 60s after legit)
started: Mon Nov  9 10:40:27 CET 2026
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
+ 742s  run end
```

## Legit users DURING the attack (306 s window)
```
requests=31182.6   failed=1584.2
worst P95=81.8 ms   worst P99=83.3 ms   (worst moment during the attack, k6 via Prometheus)
requests labelled "attack" by the detector: 163466.5
```

## Detector mistakes (whole run)
```
legit requests wrongly blocked (403, false positives): 3779.6
attack requests let through to the app (not 403):     8500.9
```

## Legit users (k6, whole 12 min run)
```
http_req_duration..............: avg=2.6ms  p(50)=2.56ms p(90)=4.08ms p(95)=5.09ms p(99)=11.01ms max=198.96ms
http_req_failed................: 5.14%  3775 out of 73412
http_reqs......................: 73412  101.959382/s
checks_succeeded...: 94.85% 69637 out of 73412
```

## Attack (k6)
```
http_req_duration..............: avg=328.76µs p(50)=117.37µs p(90)=309.26µs p(95)=1ms    p(99)=4.02ms  max=77.95ms
http_req_failed................: 94.98% 159568 out of 167998
http_reqs......................: 167998 559.982954/s
```
