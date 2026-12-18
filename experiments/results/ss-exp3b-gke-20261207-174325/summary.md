# SeatSurge Exp 3b - Rate limit 30 req/s per IP, distributed flood (32 IPs)

```
experiment: SeatSurge Exp 3b - Rate limit 30 req/s per IP, distributed flood (32 IPs)
target: event-service pods
hpa: passed   target: 200 req/s per pod   rate_limit: 30 req/s per IP (burst 60)   block_attack: false
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 32 pods x 25 req/s = 800 req/s (RATE=25 RAMP=180 DURATION=300, starts 60s after legit)
started: Mon  7 Dec 2026 17:43:25 CET
```

## Scaling (event-service)
```
max_replicas=5
time_to_max_s=278   (from legit start)
time_to_max_after_attack_s=215
pod_minutes=33.3
extra_pod_minutes=22.4   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  63s  attack start (32 pods x 25 req/s)
+ 381s  attack finished
+ 728s  legit traffic finished
+ 739s  run end
```

## Legit users DURING the attack (318 s window)
```
requests=32398.1   failed=0.0
worst P95=4622.6 ms   worst P99=6967.5 ms   (worst moment during the attack, worst of all legit IPs)
```

## Rate limiter (whole run, counted by the proxy)
```
legit requests limited (429, wrongly limited):  0.0 of 73864.8
attack requests limited (429):                  0.0 of 167624.5
attack requests that passed the limit:          167624.5
k6 cross-check (attacker side): sent 168847.8, answered 200: 168843.8
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73465 requests, 100 failed (0.14%)
Prometheus (approximate):       73408.5 requests, 52.5 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261207-174507-0-zjrpn http_req_duration..............: avg=111.71ms p(50)=7.12ms p(90)=10.16ms p(95)=62.06ms p(99)=4.32s max=7.01s
  k6m-ss-users-20261207-174507-1-t4kjs http_req_duration..............: avg=107.09ms p(50)=7.22ms p(90)=10.35ms p(95)=54.37ms p(99)=4s max=6.79s
  k6m-ss-users-20261207-174507-2-bxq6b http_req_duration..............: avg=111.97ms p(50)=6.95ms p(90)=9.93ms p(95)=61.69ms p(99)=4.13s max=7.05s
  k6m-ss-users-20261207-174507-3-dp2nr http_req_duration..............: avg=109.18ms p(50)=7.14ms p(90)=10.37ms p(95)=46.04ms p(99)=4.14s max=6.8s
  k6m-ss-users-20261207-174507-4-z6jc7 http_req_duration..............: avg=113.49ms p(50)=6.99ms p(90)=10.3ms p(95)=58.98ms p(99)=4.13s max=6.71s
  k6m-ss-users-20261207-174507-0-zjrpn http_req_failed................: 0.15% 23 out of 14703
  k6m-ss-users-20261207-174507-1-t4kjs http_req_failed................: 0.12% 19 out of 14698
  k6m-ss-users-20261207-174507-2-bxq6b http_req_failed................: 0.12% 19 out of 14691
  k6m-ss-users-20261207-174507-3-dp2nr http_req_failed................: 0.12% 18 out of 14708
  k6m-ss-users-20261207-174507-4-z6jc7 http_req_failed................: 0.14% 21 out of 14665
```

## Attack (k6)
```
32 attacker pods, k6 totals: 167442 requests, 16 failed (0.01%)
(per-pod k6 summaries are in k6-attack.log)
```
