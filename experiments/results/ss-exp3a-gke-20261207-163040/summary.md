# SeatSurge Exp 3a - Rate limit 30 req/s per IP, concentrated flood (1 IP)

```
experiment: SeatSurge Exp 3a - Rate limit 30 req/s per IP, concentrated flood (1 IP)
target: event-service pods
hpa: passed   target: 200 req/s per pod   rate_limit: 30 req/s per IP (burst 60)   block_attack: false
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 1 pod x 800 req/s = 800 req/s (RATE=800 RAMP=180 DURATION=300, starts 60s after legit)
started: Mon  7 Dec 2026 16:30:40 CET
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
+ 369s  attack finished
+ 729s  legit traffic finished
+ 740s  run end
```

## Legit users DURING the attack (307 s window)
```
requests=31313.7   failed=0.0
worst P95=109.8 ms   worst P99=115.7 ms   (worst moment during the attack, worst of all legit IPs)
```

## Rate limiter (whole run, counted by the proxy)
```
legit requests limited (429, wrongly limited):  0.0 of 73616.3
attack requests limited (429):                  159130.7 of 168092.8
attack requests that passed the limit:          8962.1
k6 cross-check (attacker side): sent 169441.6, answered 200: 9031.3
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73517 requests, 0 failed (0.00%)
Prometheus (approximate):       73511.0 requests, 0.0 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261207-163223-0-x848h http_req_duration..............: avg=7.82ms p(50)=8.58ms p(90)=11.94ms p(95)=12.75ms p(99)=14.39ms max=104.63ms
  k6m-ss-users-20261207-163223-1-hb8dj http_req_duration..............: avg=7.51ms p(50)=8.28ms p(90)=11.63ms p(95)=12.53ms p(99)=14.42ms max=98.09ms 
  k6m-ss-users-20261207-163223-2-ft6jc http_req_duration..............: avg=7.39ms p(50)=8.17ms p(90)=11.5ms p(95)=12.34ms p(99)=14.15ms max=113.12ms
  k6m-ss-users-20261207-163223-3-8xfgv http_req_duration..............: avg=7.5ms p(50)=8.33ms p(90)=11.43ms p(95)=12.28ms p(99)=14.27ms max=107.25ms
  k6m-ss-users-20261207-163223-4-k9jdd http_req_duration..............: avg=7.59ms p(50)=8.37ms p(90)=11.71ms p(95)=12.55ms p(99)=14.37ms max=112.61ms
  k6m-ss-users-20261207-163223-0-x848h http_req_failed................: 0.00% 0 out of 14695
  k6m-ss-users-20261207-163223-1-hb8dj http_req_failed................: 0.00% 0 out of 14699
  k6m-ss-users-20261207-163223-2-ft6jc http_req_failed................: 0.00% 0 out of 14714
  k6m-ss-users-20261207-163223-3-8xfgv http_req_failed................: 0.00% 0 out of 14703
  k6m-ss-users-20261207-163223-4-k9jdd http_req_failed................: 0.00% 0 out of 14706
```

## Attack (k6)
```
  k6-ss-attack-flood-20261207-163325-2gckz http_req_duration..............: avg=1.02ms p(50)=627.25µs p(90)=867.15µs p(95)=3.23ms p(99)=11.28ms max=20.92ms
  k6-ss-attack-flood-20261207-163325-2gckz http_req_failed................: 94.66% 159040 out of 167997
```
