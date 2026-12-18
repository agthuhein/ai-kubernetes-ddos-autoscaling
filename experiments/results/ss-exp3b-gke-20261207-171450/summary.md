# SeatSurge Exp 3b - Rate limit 30 req/s per IP, distributed flood (32 IPs)

```
experiment: SeatSurge Exp 3b - Rate limit 30 req/s per IP, distributed flood (32 IPs)
target: event-service pods
hpa: passed   target: 200 req/s per pod   rate_limit: 30 req/s per IP (burst 60)   block_attack: false
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 32 pods x 25 req/s = 800 req/s (RATE=25 RAMP=180 DURATION=300, starts 60s after legit)
started: Mon  7 Dec 2026 17:14:50 CET
```

## Scaling (event-service)
```
max_replicas=5
time_to_max_s=296   (from legit start)
time_to_max_after_attack_s=234
pod_minutes=32.6
extra_pod_minutes=21.5   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  62s  attack start (32 pods x 25 req/s)
+ 381s  attack finished
+ 735s  legit traffic finished
+ 747s  run end
```

## Legit users DURING the attack (319 s window)
```
requests=32547.9   failed=14.0
worst P95=8065.1 ms   worst P99=8141.0 ms   (worst moment during the attack, worst of all legit IPs)
```

## Rate limiter (whole run, counted by the proxy)
```
legit requests limited (429, wrongly limited):  0.0 of 73813.6
attack requests limited (429):                  0.0 of 157152.4
attack requests that passed the limit:          157152.4
k6 cross-check (attacker side): sent 158242.2, answered 200: 158115.4
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73616 requests, 44 failed (0.06%)
Prometheus (approximate):       73573.6 requests, 20.0 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261207-171634-0-hk6sj http_req_duration..............: avg=479.87ms p(50)=7.81ms p(90)=1.44s p(95)=4.82s p(99)=5.97s max=8.08s
  k6m-ss-users-20261207-171634-1-xltg9 http_req_duration..............: avg=479.7ms p(50)=7.73ms p(90)=1.55s p(95)=4.82s p(99)=5.91s max=8.06s
  k6m-ss-users-20261207-171634-2-dmr8q http_req_duration..............: avg=481.26ms p(50)=8ms p(90)=1.62s p(95)=4.81s p(99)=5.9s max=8.21s
  k6m-ss-users-20261207-171634-3-bhhg7 http_req_duration..............: avg=469.21ms p(50)=7.68ms p(90)=1.41s p(95)=4.71s p(99)=5.89s max=7.94s
  k6m-ss-users-20261207-171634-4-846hc http_req_duration..............: avg=473.53ms p(50)=8ms p(90)=1.33s p(95)=4.78s p(99)=5.92s max=7.17s
  k6m-ss-users-20261207-171634-0-hk6sj http_req_failed................: 0.06% 10 out of 14731
  k6m-ss-users-20261207-171634-1-xltg9 http_req_failed................: 0.08% 13 out of 14727
  k6m-ss-users-20261207-171634-2-dmr8q http_req_failed................: 0.06% 10 out of 14742
  k6m-ss-users-20261207-171634-3-bhhg7 http_req_failed................: 0.05% 8 out of 14717
  k6m-ss-users-20261207-171634-4-846hc http_req_failed................: 0.02% 3 out of 14699
```

## Attack (k6)
```
32 attacker pods, k6 totals: 156947 requests, 154 failed (0.10%)
(per-pod k6 summaries are in k6-attack.log)
```
