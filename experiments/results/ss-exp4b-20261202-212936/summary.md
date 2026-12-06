# SeatSurge Exp 4b - LUCID (public model) blocks, distributed flood (keep-alive)

```
experiment: SeatSurge Exp 4b - LUCID (public model) blocks, distributed flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v1 (model 10t-10n-public-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.244.2.0/24   legit range 10.244.1.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 32 pods x 25 req/s = 800 req/s (RATE=25 RAMP=180 DURATION=300, starts 60s after legit)
started: Wed  2 Dec 2026 21:29:36 CET
```

## Scaling (event-service)
```
max_replicas=4
time_to_max_s=216   (from legit start)
time_to_max_after_attack_s=156
pod_minutes=23.9
extra_pod_minutes=12.0   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  60s  attack start (32 pods x 25 req/s - keep-alive)
+ 389s  attack finished
+ 727s  legit traffic finished
+ 737s  run end
```

## Legit users DURING the attack (329 s window)
```
requests=32575.9   failed=9181.9
worst P95=10062.4 ms   worst P99=10152.2 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           1831.3 of 87600.2  (2.1 %)
legit requests blocked (403, mistakes):  1205.5 of 73655.8  (1.6 %)
proxy could not reach the sidecar (polls): 12.0
k6 cross-check (attacker side): sent 88080.7, answered 200: 65947.0
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 79 (10 s each)   model per window: median 68 ms, max 20981 ms
delay after the end of a window until LUCID decided: median 1.9 s, max 110.5 s   <- detector fell behind real time
attack connections (samples) flagged: 2,769 of 64,993 (4.3%)
legit connections (samples) flagged:  11,666 of 54,197 (21.5%)
attacker IPs ever on the block list:  7 of 32   first listed 37 s after attack start (window start)
legit IPs ever on the block list:     2 of 10   (10.244.1.89, 10.244.1.93)
attack windows with an attacker IP on the list: 3 of 32
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73245 requests, 10919 failed (14.91%)
Prometheus (approximate):       73284.9 requests, 10998.9 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261202-213115-0-sv7sm http_req_duration..............: avg=1.59s p(50)=4.46ms p(90)=10s p(95)=10s p(99)=10.02s max=10.26s
  k6m-ss-users-20261202-213115-1-wl5w7 http_req_duration..............: avg=1.57s p(50)=4.94ms p(90)=9.99s p(95)=10s p(99)=10.02s max=10.31s
  k6m-ss-users-20261202-213115-2-lj4pn http_req_duration..............: avg=1.55s p(50)=4.07ms p(90)=9.99s p(95)=10s p(99)=10.01s max=10.32s
  k6m-ss-users-20261202-213115-3-bf89m http_req_duration..............: avg=1.59s p(50)=4.35ms p(90)=10s p(95)=10s p(99)=10.02s max=10.28s
  k6m-ss-users-20261202-213115-4-qzvsl http_req_duration..............: avg=1.52s p(50)=4.14ms p(90)=9.99s p(95)=10s p(99)=10.02s max=10.28s
  k6m-ss-users-20261202-213115-0-sv7sm http_req_failed................: 17.76% 2599 out of 14634
  k6m-ss-users-20261202-213115-1-wl5w7 http_req_failed................: 13.34% 1955 out of 14654
  k6m-ss-users-20261202-213115-2-lj4pn http_req_failed................: 12.99% 1904 out of 14657
  k6m-ss-users-20261202-213115-3-bf89m http_req_failed................: 17.68% 2589 out of 14641
  k6m-ss-users-20261202-213115-4-qzvsl http_req_failed................: 12.77% 1872 out of 14659
```

## Attack (k6)
```
32 attacker pods, k6 totals: 87204 requests, 21831 failed (25.03%)
(per-pod k6 summaries are in k6-attack.log)
```
