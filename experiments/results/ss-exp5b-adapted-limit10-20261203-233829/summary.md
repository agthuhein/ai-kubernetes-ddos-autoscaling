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
started: Thu  3 Dec 2026 23:38:29 CET
```

## Scaling (event-service)
```
max_replicas=3
time_to_max_s=174   (from legit start)
time_to_max_after_attack_s=114
pod_minutes=20.2
extra_pod_minutes=8.6   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  60s  attack start (32 pods x 25 req/s - keep-alive)
+ 416s  attack finished
+ 735s  legit traffic finished
+ 745s  run end
```

## Legit users DURING the attack (356 s window)
```
requests=33672.5   failed=26352.3
worst P95=11066.4 ms   worst P99=11681.4 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests from listed IPs:          40125.9 of 95317.0  (42.1 %)
  of these limited (429):                 10815.1  (11.3 % of all attack requests stopped)
legit requests from listed IPs (mistakes): 16795.5 of 72248.6  (23.2 %)
  of these limited (429):                 8076.0  (11.2 % of all legit requests stopped)
proxy could not reach the sidecar (polls): 67.0
k6 cross-check (attacker side): sent 97005.0, answered 200: 6412.0
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 80 (10 s each)   model per window: median 206 ms, max 18548 ms
delay after the end of a window until LUCID decided: median 4.0 s, max 108.2 s   <- detector fell behind real time
attack connections (samples) flagged: 29,701 of 69,894 (42.5%)
legit connections (samples) flagged:  16,982 of 70,676 (24.0%)
attacker IPs ever on the block list:  32 of 32   first listed 5 s after attack start (window start)
legit IPs ever on the block list:     5 of 10   (10.244.3.139, 10.244.3.140, 10.244.3.141, 10.244.3.142, 10.244.3.143)
attack windows with an attacker IP on the list: 32 of 35
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  72095 requests, 32914 failed (45.65%)
Prometheus (approximate):       72167.2 requests, 32929.5 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261203-234009-4-n9s2n http_req_duration..............: avg=2.17s p(50)=19.89ms p(90)=10s p(95)=10.01s p(99)=10.18s max=11.38s
  k6m-ss-users-20261203-234009-0-t7zwn http_req_duration..............: avg=2.22s p(50)=21.34ms p(90)=10s p(95)=10.01s p(99)=10.21s max=11.86s
  k6m-ss-users-20261203-234009-1-r655z http_req_duration..............: avg=2.22s p(50)=20.29ms p(90)=10s p(95)=10.01s p(99)=10.21s max=11.47s
  k6m-ss-users-20261203-234009-2-hs5ht http_req_duration..............: avg=2.25s p(50)=18.52ms p(90)=10s p(95)=10.02s p(99)=10.24s max=11.14s
  k6m-ss-users-20261203-234009-3-bbwfx http_req_duration..............: avg=2.17s p(50)=19.28ms p(90)=10s p(95)=10.01s p(99)=10.17s max=11.73s
  k6m-ss-users-20261203-234009-4-n9s2n http_req_failed................: 44.58% 6438 out of 14439
  k6m-ss-users-20261203-234009-0-t7zwn http_req_failed................: 42.33% 6105 out of 14419
  k6m-ss-users-20261203-234009-1-r655z http_req_failed................: 45.76% 6591 out of 14403
  k6m-ss-users-20261203-234009-2-hs5ht http_req_failed................: 47.96% 6905 out of 14396
  k6m-ss-users-20261203-234009-3-bbwfx http_req_failed................: 47.61% 6875 out of 14438
```

## Attack (k6)
```
32 attacker pods, k6 totals: 95449 requests, 89265 failed (93.52%)
(per-pod k6 summaries are in k6-attack.log)
```
