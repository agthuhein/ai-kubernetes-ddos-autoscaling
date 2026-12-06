# SeatSurge Exp 3b - Rate limit 30 req/s per IP, distributed flood (32 IPs)

```
experiment: SeatSurge Exp 3b - Rate limit 30 req/s per IP, distributed flood (32 IPs)
target: event-service pods
hpa: passed   target: 200 req/s per pod   rate_limit: 30 req/s per IP (burst 60)   block_attack: false
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 32 pods x 25 req/s = 800 req/s (RATE=25 RAMP=180 DURATION=300, starts 60s after legit)
started: Mon Nov  9 22:32:00 CET 2026
```

## Scaling (event-service)
```
max_replicas=5
time_to_max_s=276   (from legit start)
time_to_max_after_attack_s=216
pod_minutes=37.0
extra_pod_minutes=24.9   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  60s  attack start (32 pods x 25 req/s)
+ 367s  attack finished
+ 727s  legit traffic finished
+ 737s  run end
```

## Legit users DURING the attack (307 s window)
```
requests=31226.4   failed=16.0
worst P95=7861.9 ms   worst P99=7944.6 ms   (worst moment during the attack, worst of all legit IPs)
```

## Rate limiter (whole run, counted by the proxy)
```
legit requests limited (429, wrongly limited):  0.0 of 73801.4
attack requests limited (429):                  0.0 of 166973.5
attack requests that passed the limit:          166973.5
k6 cross-check (attacker side): sent 167536.8, answered 200: 167499.3
```

## Legit users (whole run): 73426.2 requests, 173.6 failed
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261109-223339-1-9zn5t http_req_duration..............: avg=59.53ms p(50)=2.94ms p(90)=8.99ms p(95)=74.74ms p(99)=2s max=7.46s
  k6m-ss-users-20261109-223339-2-vwlj7 http_req_duration..............: avg=59.68ms p(50)=2.82ms p(90)=8.82ms p(95)=76.34ms p(99)=2s max=6.76s
  k6m-ss-users-20261109-223339-3-ttvdq http_req_duration..............: avg=58.4ms p(50)=2.93ms p(90)=9.22ms p(95)=70.26ms p(99)=2s max=7.96s
  k6m-ss-users-20261109-223339-4-rvj68 http_req_duration..............: avg=60.72ms p(50)=3.03ms p(90)=8.11ms p(95)=77.9ms p(99)=2s max=7.11s
  k6m-ss-users-20261109-223339-0-96mqj http_req_duration..............: avg=58.56ms p(50)=3.07ms p(90)=8.94ms p(95)=70.76ms p(99)=2s max=7.46s
  k6m-ss-users-20261109-223339-1-9zn5t http_req_failed................: 0.38% 57 out of 14690
  k6m-ss-users-20261109-223339-2-vwlj7 http_req_failed................: 0.43% 64 out of 14699
  k6m-ss-users-20261109-223339-3-ttvdq http_req_failed................: 0.42% 63 out of 14728
  k6m-ss-users-20261109-223339-4-rvj68 http_req_failed................: 0.39% 58 out of 14717
  k6m-ss-users-20261109-223339-0-96mqj http_req_failed................: 0.40% 59 out of 14698
```

## Attack (k6)
```
32 attacker pods; totals above (per-pod k6 summaries are in k6-attack.log)
```
