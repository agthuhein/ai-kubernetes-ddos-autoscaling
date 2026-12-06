# SeatSurge Exp 4a - LUCID (public model) blocks, concentrated flood (keep-alive)

```
experiment: SeatSurge Exp 4a - LUCID (public model) blocks, concentrated flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v1 (model 10t-10n-public-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.244.2.0/24   legit range 10.244.1.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 1 pod x 800 req/s = 800 req/s (RATE=800 RAMP=180 DURATION=300, starts 60s after legit)
started: Wed  2 Dec 2026 20:41:42 CET
```

## Scaling (event-service)
```
max_replicas=3
time_to_max_s=160   (from legit start)
time_to_max_after_attack_s=99
pod_minutes=21.6
extra_pod_minutes=9.6   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  61s  attack start (1 pod x 800 req/s - keep-alive)
+ 383s  attack finished
+ 730s  legit traffic finished
+ 741s  run end
```

## Legit users DURING the attack (322 s window)
```
requests=32709.7   failed=6506.3
worst P95=10036.7 ms   worst P99=10150.9 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           0.0 of 85669.7  (0.0 %)
legit requests blocked (403, mistakes):  0.0 of 73827.5  (0.0 %)
proxy could not reach the sidecar (polls): 2.0
k6 cross-check (attacker side): sent 86231.6, answered 200: 65631.2
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 80 (10 s each)   model per window: median 49 ms, max 11339 ms
delay after the end of a window until LUCID decided: median 2.8 s, max 48.4 s   <- detector fell behind real time
attack connections (samples) flagged: 3,990 of 48,786 (8.2%)
legit connections (samples) flagged:  4,113 of 40,313 (10.2%)
attacker IPs ever on the block list:  0 of 1
legit IPs ever on the block list:     0 of 10
attack windows with an attacker IP on the list: 0 of 32
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73447 requests, 6522 failed (8.88%)
Prometheus (approximate):       73380.6 requests, 6500.3 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261202-204322-0-bnrmw http_req_duration..............: avg=1.23s p(50)=5.16ms p(90)=8.12s p(95)=10s p(99)=10.01s max=10.28s
  k6m-ss-users-20261202-204322-1-9c9pf http_req_duration..............: avg=1.24s p(50)=5.93ms p(90)=7.92s p(95)=10s p(99)=10.01s max=10.22s
  k6m-ss-users-20261202-204322-2-mcsld http_req_duration..............: avg=1.24s p(50)=6.14ms p(90)=7.9s p(95)=10s p(99)=10.01s max=10.22s
  k6m-ss-users-20261202-204322-3-8lzxx http_req_duration..............: avg=1.21s p(50)=6.12ms p(90)=7.36s p(95)=10s p(99)=10.01s max=10.24s
  k6m-ss-users-20261202-204322-4-cxsmv http_req_duration..............: avg=1.21s p(50)=6.21ms p(90)=7.39s p(95)=10s p(99)=10.01s max=10.25s
  k6m-ss-users-20261202-204322-0-bnrmw http_req_failed................: 8.98% 1319 out of 14676
  k6m-ss-users-20261202-204322-1-9c9pf http_req_failed................: 8.83% 1299 out of 14696
  k6m-ss-users-20261202-204322-2-mcsld http_req_failed................: 9.24% 1359 out of 14692
  k6m-ss-users-20261202-204322-3-8lzxx http_req_failed................: 8.68% 1276 out of 14687
  k6m-ss-users-20261202-204322-4-cxsmv http_req_failed................: 8.63% 1269 out of 14696
```

## Attack (k6)
```
  k6-ss-attack-flood-20261202-204423-flq56 http_req_duration..............: avg=3.33s p(50)=204.28ms p(90)=10s p(95)=10s p(99)=10.02s max=10.31s
  k6-ss-attack-flood-20261202-204423-flq56 http_req_failed................: 23.80% 20339 out of 85437
  k6-ss-attack-flood-20261202-204423-flq56 dropped_iterations.............: 82558 266.656862/s
```
