# SeatSurge Exp 3b - Rate limit 30 req/s per IP, distributed flood (32 IPs)

```
experiment: SeatSurge Exp 3b - Rate limit 30 req/s per IP, distributed flood (32 IPs)
target: event-service pods
hpa: passed   target: 200 req/s per pod   rate_limit: 30 req/s per IP (burst 60)   block_attack: false
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 32 pods x 25 req/s = 800 req/s (RATE=25 RAMP=180 DURATION=300, starts 60s after legit)
started: Mon  7 Dec 2026 17:29:09 CET
```

## Scaling (event-service)
```
max_replicas=4
time_to_max_s=220   (from legit start)
time_to_max_after_attack_s=158
pod_minutes=27.8
extra_pod_minutes=16.8   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  62s  attack start (32 pods x 25 req/s)
+ 381s  attack finished
+ 735s  legit traffic finished
+ 746s  run end
```

## Legit users DURING the attack (319 s window)
```
requests=32481.0   failed=40.4
worst P95=9427.3 ms   worst P99=9699.5 ms   (worst moment during the attack, worst of all legit IPs)
```

## Rate limiter (whole run, counted by the proxy)
```
legit requests limited (429, wrongly limited):  0.0 of 73606.7
attack requests limited (429):                  0.0 of 158918.0
attack requests that passed the limit:          158918.0
k6 cross-check (attacker side): sent 160025.4, answered 200: 159737.9
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73508 requests, 256 failed (0.35%)
Prometheus (approximate):       73507.9 requests, 263.2 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261207-173050-1-jxv7b http_req_duration..............: avg=516.12ms p(50)=9.15ms p(90)=2s p(95)=3.95s p(99)=6.76s max=9.12s
  k6m-ss-users-20261207-173050-2-bn2kx http_req_duration..............: avg=511.88ms p(50)=9.14ms p(90)=2s p(95)=3.8s p(99)=6.73s max=9.57s
  k6m-ss-users-20261207-173050-3-6jk7p http_req_duration..............: avg=525.17ms p(50)=9.29ms p(90)=2s p(95)=4.02s p(99)=6.78s max=9.28s
  k6m-ss-users-20261207-173050-4-gp6pf http_req_duration..............: avg=511.25ms p(50)=8.91ms p(90)=2s p(95)=3.95s p(99)=6.73s max=9.76s
  k6m-ss-users-20261207-173050-0-nl2j7 http_req_duration..............: avg=504.33ms p(50)=8.96ms p(90)=2s p(95)=3.96s p(99)=6.7s max=9.17s
  k6m-ss-users-20261207-173050-1-jxv7b http_req_failed................: 0.35% 53 out of 14723
  k6m-ss-users-20261207-173050-2-bn2kx http_req_failed................: 0.38% 57 out of 14679
  k6m-ss-users-20261207-173050-3-6jk7p http_req_failed................: 0.37% 55 out of 14700
  k6m-ss-users-20261207-173050-4-gp6pf http_req_failed................: 0.29% 44 out of 14701
  k6m-ss-users-20261207-173050-0-nl2j7 http_req_failed................: 0.31% 47 out of 14705
```

## Attack (k6)
```
32 attacker pods, k6 totals: 158705 requests, 306 failed (0.19%)
(per-pod k6 summaries are in k6-attack.log)
```
