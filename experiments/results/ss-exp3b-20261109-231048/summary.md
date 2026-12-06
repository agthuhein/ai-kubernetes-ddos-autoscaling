# SeatSurge Exp 3b - Rate limit 30 req/s per IP, distributed flood (32 IPs)

```
experiment: SeatSurge Exp 3b - Rate limit 30 req/s per IP, distributed flood (32 IPs)
target: event-service pods
hpa: passed   target: 200 req/s per pod   rate_limit: 30 req/s per IP (burst 60)   block_attack: false
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 32 pods x 25 req/s = 800 req/s (RATE=25 RAMP=180 DURATION=300, starts 60s after legit)
started: Mon Nov  9 23:10:48 CET 2026
```

## Scaling (event-service)
```
max_replicas=5
time_to_max_s=261   (from legit start)
time_to_max_after_attack_s=200
pod_minutes=37.4
extra_pod_minutes=25.3   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  61s  attack start (32 pods x 25 req/s)
+ 368s  attack finished
+ 728s  legit traffic finished
+ 738s  run end
```

## Legit users DURING the attack (307 s window)
```
requests=31266.3   failed=36.2
worst P95=5532.9 ms   worst P99=5738.8 ms   (worst moment during the attack, worst of all legit IPs)
```

## Rate limiter (whole run, counted by the proxy)
```
legit requests limited (429, wrongly limited):  0.0 of 74042.6
attack requests limited (429):                  0.0 of 168788.7
attack requests that passed the limit:          168788.7
k6 cross-check (attacker side): sent 169351.5, answered 200: 169045.8
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73500 requests, 287 failed (0.39%)
Prometheus (approximate):       73397.4 requests, 185.2 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261109-231226-3-8qn5b http_req_duration..............: avg=88.74ms p(50)=3.26ms p(90)=62.66ms p(95)=496.31ms p(99)=2s max=5.51s
  k6m-ss-users-20261109-231226-4-lc9kn http_req_duration..............: avg=96.7ms p(50)=3.15ms p(90)=67.91ms p(95)=563.67ms p(99)=2.09s max=5.25s
  k6m-ss-users-20261109-231226-0-gg856 http_req_duration..............: avg=87.94ms p(50)=3.16ms p(90)=61.27ms p(95)=501.46ms p(99)=2s max=5.79s
  k6m-ss-users-20261109-231226-1-dwhhn http_req_duration..............: avg=89.21ms p(50)=3.08ms p(90)=60.88ms p(95)=482.88ms p(99)=2s max=5.03s
  k6m-ss-users-20261109-231226-2-m5pj5 http_req_duration..............: avg=95.04ms p(50)=3.36ms p(90)=62.68ms p(95)=520.21ms p(99)=2.01s max=5.47s
  k6m-ss-users-20261109-231226-3-8qn5b http_req_failed................: 0.36% 54 out of 14682
  k6m-ss-users-20261109-231226-4-lc9kn http_req_failed................: 0.38% 57 out of 14682
  k6m-ss-users-20261109-231226-0-gg856 http_req_failed................: 0.40% 60 out of 14725
  k6m-ss-users-20261109-231226-1-dwhhn http_req_failed................: 0.36% 54 out of 14710
  k6m-ss-users-20261109-231226-2-m5pj5 http_req_failed................: 0.42% 62 out of 14701
```

## Attack (k6)
```
32 attacker pods, k6 totals: 167940 requests, 310 failed (0.18%)
(per-pod k6 summaries are in k6-attack.log)
```
