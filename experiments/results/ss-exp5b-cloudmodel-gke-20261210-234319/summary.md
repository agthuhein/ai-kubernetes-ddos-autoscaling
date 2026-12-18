# SeatSurge Exp 5b - LUCID (cloud model), distributed flood (keep-alive)

```
experiment: SeatSurge Exp 5b - LUCID (cloud model), distributed flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v4 (model 10t-10n-cloud-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 RECHECK=false TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.28.3.0/24   legit range 10.28.2.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 32 pods x 25 req/s = 800 req/s (RATE=25 RAMP=180 DURATION=300, starts 60s after legit)
started: Thu 10 Dec 2026 23:43:20 CET
```

## Scaling (event-service)
```
max_replicas=5
time_to_max_s=291   (from legit start)
time_to_max_after_attack_s=229
pod_minutes=32.8
extra_pod_minutes=21.6   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  62s  attack start (32 pods x 25 req/s - keep-alive)
+ 385s  attack finished
+ 728s  legit traffic finished
+ 739s  run end
```

## Legit users DURING the attack (323 s window)
```
requests=32966.5   failed=2552.5
worst P95=7119.0 ms   worst P99=7119.0 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           7813.4 of 161162.9  (4.8 %)
legit requests blocked (403, mistakes):  3612.7 of 73785.5  (4.9 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 162472.5, answered 200: 154185.7
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 81 (10 s each)   model per window: median 37 ms, max 1356 ms
delay after the end of a window until LUCID decided: median 2.2 s, max 24.1 s   <- detector fell behind real time
attack connections (samples) flagged: 6,743 of 46,704 (14.4%)
legit connections (samples) flagged:  1,395 of 19,824 (7.0%)
attacker IPs ever on the block list:  32 of 32   first listed 7 s after attack start (window start)
legit IPs ever on the block list:     4 of 10   (10.28.2.51, 10.28.2.52, 10.28.2.53, 10.28.2.54)
attack windows with an attacker IP on the list: 5 of 32
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73393 requests, 3635 failed (4.95%)
Prometheus (approximate):       73488.0 requests, 3749.3 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261210-234507-4-m2d7p http_req_duration..............: avg=316.15ms p(50)=8.9ms p(90)=1.2s p(95)=2.67s p(99)=4.46s max=7.24s
  k6m-ss-users-20261210-234507-0-5mtfd http_req_duration..............: avg=380.15ms p(50)=8.64ms p(90)=1.43s p(95)=3.19s p(99)=5.46s max=7.85s
  k6m-ss-users-20261210-234507-1-rrzvq http_req_duration..............: avg=324.76ms p(50)=8.36ms p(90)=1.24s p(95)=2.71s p(99)=4.65s max=7.28s
  k6m-ss-users-20261210-234507-2-qbp44 http_req_duration..............: avg=323.34ms p(50)=8.56ms p(90)=1.22s p(95)=2.71s p(99)=4.68s max=7.17s
  k6m-ss-users-20261210-234507-3-ttq8f http_req_duration..............: avg=416.1ms p(50)=9.34ms p(90)=1.79s p(95)=3.18s p(99)=5.66s max=7.9s
  k6m-ss-users-20261210-234507-4-m2d7p http_req_failed................: 4.11% 605 out of 14697
  k6m-ss-users-20261210-234507-0-5mtfd http_req_failed................: 4.13% 607 out of 14685
  k6m-ss-users-20261210-234507-1-rrzvq http_req_failed................: 8.22% 1205 out of 14642
  k6m-ss-users-20261210-234507-2-qbp44 http_req_failed................: 8.23% 1208 out of 14674
  k6m-ss-users-20261210-234507-3-ttq8f http_req_failed................: 0.06% 10 out of 14695
```

## Attack (k6)
```
32 attacker pods, k6 totals: 160597 requests, 7924 failed (4.93%)
(per-pod k6 summaries are in k6-attack.log)
```
