# SeatSurge Exp 3a - Rate limit 30 req/s per IP, concentrated flood (1 IP)

```
experiment: SeatSurge Exp 3a - Rate limit 30 req/s per IP, concentrated flood (1 IP)
target: event-service pods
hpa: passed   target: 200 req/s per pod   rate_limit: 30 req/s per IP (burst 60)   block_attack: false
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 1 pod x 800 req/s = 800 req/s (RATE=800 RAMP=180 DURATION=300, starts 60s after legit)
started: Mon  7 Dec 2026 16:44:52 CET
```

## Scaling (event-service)
```
max_replicas=1
time_to_max_s=n/a   (never scaled)
pod_minutes=11.0
extra_pod_minutes=0.0   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  62s  attack start (1 pod x 800 req/s)
+ 378s  attack finished
+ 727s  legit traffic finished
+ 739s  run end
```

## Legit users DURING the attack (316 s window)
```
requests=32243.6   failed=0.0
worst P95=158.6 ms   worst P99=223.7 ms   (worst moment during the attack, worst of all legit IPs)
```

## Rate limiter (whole run, counted by the proxy)
```
legit requests limited (429, wrongly limited):  0.0 of 73989.5
attack requests limited (429):                  159390.5 of 168367.3
attack requests that passed the limit:          8976.8
k6 cross-check (attacker side): sent 169439.5, answered 200: 9031.2
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73589 requests, 0 failed (0.00%)
Prometheus (approximate):       73580.5 requests, 0.0 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261207-164634-0-zddqd http_req_duration..............: avg=7.32ms p(50)=7.74ms p(90)=11.69ms p(95)=12.73ms p(99)=14.67ms max=86.71ms 
  k6m-ss-users-20261207-164634-1-ncgfm http_req_duration..............: avg=7.21ms p(50)=7.83ms p(90)=11.24ms p(95)=12.23ms p(99)=14.39ms max=96.74ms 
  k6m-ss-users-20261207-164634-2-h9mnm http_req_duration..............: avg=7.42ms p(50)=8.06ms p(90)=11.41ms p(95)=12.39ms p(99)=14.67ms max=97.51ms 
  k6m-ss-users-20261207-164634-3-lrsbb http_req_duration..............: avg=7.12ms p(50)=7.68ms p(90)=11.19ms p(95)=12.28ms p(99)=14.41ms max=117.02ms
  k6m-ss-users-20261207-164634-4-p5hrc http_req_duration..............: avg=7.04ms p(50)=7.58ms p(90)=11.18ms p(95)=12.25ms p(99)=14.49ms max=86.02ms 
  k6m-ss-users-20261207-164634-0-zddqd http_req_failed................: 0.00% 0 out of 14734
  k6m-ss-users-20261207-164634-1-ncgfm http_req_failed................: 0.00% 0 out of 14711
  k6m-ss-users-20261207-164634-2-h9mnm http_req_failed................: 0.00% 0 out of 14695
  k6m-ss-users-20261207-164634-3-lrsbb http_req_failed................: 0.00% 0 out of 14721
  k6m-ss-users-20261207-164634-4-p5hrc http_req_failed................: 0.00% 0 out of 14728
```

## Attack (k6)
```
  k6-ss-attack-flood-20261207-164736-6wksq http_req_duration..............: avg=1.03ms p(50)=635.44µs p(90)=856.97µs p(95)=3.28ms p(99)=11.73ms max=28.62ms
  k6-ss-attack-flood-20261207-164736-6wksq http_req_failed................: 94.66% 159038 out of 167995
```
