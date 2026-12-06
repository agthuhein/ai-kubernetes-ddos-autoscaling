# SeatSurge Exp 3b - Rate limit 30 req/s per IP, distributed flood (32 IPs)

```
experiment: SeatSurge Exp 3b - Rate limit 30 req/s per IP, distributed flood (32 IPs)
target: event-service pods
hpa: passed   target: 200 req/s per pod   rate_limit: 30 req/s per IP (burst 60)   block_attack: false
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 32 pods x 25 req/s = 800 req/s (RATE=25 RAMP=180 DURATION=300, starts 60s after legit)
started: Mon Nov  9 21:47:19 CET 2026
```

## Scaling (event-service)
```
max_replicas=5
time_to_max_s=261   (from legit start)
time_to_max_after_attack_s=200
pod_minutes=37.3
extra_pod_minutes=25.2   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  61s  attack start (32 pods x 25 req/s)
+ 367s  attack finished
+ 727s  legit traffic finished
+ 737s  run end
```

## Legit users DURING the attack (306 s window)
```
requests=0.0   failed=0.0
worst P95=? ms   worst P99=? ms   (worst moment during the attack, worst of all legit IPs)
```

## Rate limiter (whole run)
```
legit requests limited (429, wrongly limited):  0.0 of 0.0
attack requests limited (429):                  0.0 of 0.0
attack requests that passed the limit:          0.0   (answered 200: 0.0)
```

## Legit users (whole run): 0.0 requests, 0.0 failed
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261109-214856-0-qj58x http_req_duration..............: avg=6.29ms p(50)=2.63ms p(90)=4.56ms p(95)=6.36ms p(99)=30.78ms max=2s 
  k6m-ss-users-20261109-214856-1-8mgbr http_req_duration..............: avg=5.6ms p(50)=2.61ms p(90)=4.42ms p(95)=6.23ms p(99)=28.27ms max=2s 
  k6m-ss-users-20261109-214856-2-q6pd9 http_req_duration..............: avg=5.34ms p(50)=2.75ms p(90)=4.69ms p(95)=6.56ms p(99)=25.15ms max=2s 
  k6m-ss-users-20261109-214856-3-fjj4f http_req_duration..............: avg=5.57ms p(50)=2.7ms p(90)=4.61ms p(95)=6.58ms p(99)=26.78ms max=2s 
  k6m-ss-users-20261109-214856-4-cstpd http_req_duration..............: avg=5.48ms p(50)=2.8ms p(90)=4.56ms p(95)=6.05ms p(99)=28.63ms max=2s 
  k6m-ss-users-20261109-214856-0-qj58x http_req_failed................: 0.14% 22 out of 14728
  k6m-ss-users-20261109-214856-1-8mgbr http_req_failed................: 0.11% 17 out of 14702
  k6m-ss-users-20261109-214856-2-q6pd9 http_req_failed................: 0.09% 14 out of 14712
  k6m-ss-users-20261109-214856-3-fjj4f http_req_failed................: 0.10% 16 out of 14696
  k6m-ss-users-20261109-214856-4-cstpd http_req_failed................: 0.10% 15 out of 14703
```

## Attack (k6)
```
32 attacker pods; totals above (per-pod k6 summaries are in k6-attack.log)
```
