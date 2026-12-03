# SeatSurge Exp 5b - LUCID (adapted model, limit 10 req/s instead of block), distributed flood (keep-alive)

```
experiment: SeatSurge Exp 5b - LUCID (adapted model, limit 10 req/s instead of block), distributed flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v2 (model 10t-10n-adapted-v1), action limit to 10 req/s per listed IP (429)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 RECHECK=false TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.244.4.0/24   legit range 10.244.3.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 32 pods x 25 req/s = 800 req/s (RATE=25 RAMP=180 DURATION=300, starts 60s after legit)
started: Thu  3 Dec 2026 23:24:29 CET
```

## Scaling (event-service)
```
max_replicas=3
time_to_max_s=177   (from legit start)
time_to_max_after_attack_s=116
pod_minutes=17.4
extra_pod_minutes=5.7   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  61s  attack start (32 pods x 25 req/s - keep-alive)
+ 387s  attack finished
+ 725s  legit traffic finished
+ 735s  run end
```

## Legit users DURING the attack (326 s window)
```
requests=32364.7   failed=12554.1
worst P95=10903.8 ms   worst P99=11159.8 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests from listed IPs:          48573.8 of 80051.6  (60.7 %)
  of these limited (429):                 4818.7  (6.0 % of all attack requests stopped)
legit requests from listed IPs (mistakes): 17796.2 of 73275.2  (24.3 %)
  of these limited (429):                 8359.7  (11.4 % of all legit requests stopped)
proxy could not reach the sidecar (polls): 29.0
k6 cross-check (attacker side): sent 80483.3, answered 200: 58324.4
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 80 (10 s each)   model per window: median 70 ms, max 27988 ms
delay after the end of a window until LUCID decided: median 2.2 s, max 92.7 s   <- detector fell behind real time
attack connections (samples) flagged: 42,545 of 62,979 (67.6%)
legit connections (samples) flagged:  9,659 of 52,989 (18.2%)
attacker IPs ever on the block list:  32 of 32   first listed 5 s after attack start (window start)
legit IPs ever on the block list:     5 of 10   (10.244.3.129, 10.244.3.130, 10.244.3.131, 10.244.3.132, 10.244.3.133)
attack windows with an attacker IP on the list: 28 of 32
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  72818 requests, 13925 failed (19.12%)
Prometheus (approximate):       72909.7 requests, 14105.2 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261203-232607-2-j5xq6 http_req_duration..............: avg=1.25s p(50)=3.76ms p(90)=6.63s p(95)=10s p(99)=10.01s max=11.04s
  k6m-ss-users-20261203-232607-3-hrfm5 http_req_duration..............: avg=1.29s p(50)=3.97ms p(90)=7.21s p(95)=10s p(99)=10.02s max=10.41s
  k6m-ss-users-20261203-232607-4-fstml http_req_duration..............: avg=1.14s p(50)=3.94ms p(90)=5.83s p(95)=9.99s p(99)=10.02s max=11.26s
  k6m-ss-users-20261203-232607-0-ktcn5 http_req_duration..............: avg=1.31s p(50)=4.07ms p(90)=7.46s p(95)=10s p(99)=10.02s max=10.82s
  k6m-ss-users-20261203-232607-1-ntsxg http_req_duration..............: avg=1.25s p(50)=3.86ms p(90)=6.89s p(95)=10s p(99)=10.01s max=10.78s
  k6m-ss-users-20261203-232607-2-j5xq6 http_req_failed................: 18.98% 2763 out of 14552
  k6m-ss-users-20261203-232607-3-hrfm5 http_req_failed................: 18.68% 2718 out of 14549
  k6m-ss-users-20261203-232607-4-fstml http_req_failed................: 19.98% 2911 out of 14563
  k6m-ss-users-20261203-232607-0-ktcn5 http_req_failed................: 18.69% 2727 out of 14585
  k6m-ss-users-20261203-232607-1-ntsxg http_req_failed................: 19.26% 2806 out of 14569
```

## Attack (k6)
```
32 attacker pods, k6 totals: 79691 requests, 21878 failed (27.45%)
(per-pod k6 summaries are in k6-attack.log)
```
