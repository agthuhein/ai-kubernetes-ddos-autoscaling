# SeatSurge Exp 3a - Rate limit 30 req/s per IP, concentrated flood (1 IP)

```
experiment: SeatSurge Exp 3a - Rate limit 30 req/s per IP, concentrated flood (1 IP)
target: event-service pods
hpa: passed   target: 200 req/s per pod   rate_limit: 30 req/s per IP (burst 60)   block_attack: false
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 1 pod x 800 req/s = 800 req/s (RATE=800 RAMP=180 DURATION=300, starts 60s after legit)
started: Mon  7 Dec 2026 16:59:01 CET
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
+ 379s  attack finished
+ 730s  legit traffic finished
+ 741s  run end
```

## Legit users DURING the attack (317 s window)
```
requests=32287.4   failed=0.0
worst P95=180.6 ms   worst P99=215.3 ms   (worst moment during the attack, worst of all legit IPs)
```

## Rate limiter (whole run, counted by the proxy)
```
legit requests limited (429, wrongly limited):  0.0 of 74015.3
attack requests limited (429):                  159357.9 of 168333.0
attack requests that passed the limit:          8975.1
k6 cross-check (attacker side): sent 169438.6, answered 200: 9031.3
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73518 requests, 0 failed (0.00%)
Prometheus (approximate):       73512.3 requests, 0.0 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261207-170043-0-kkqmt http_req_duration..............: avg=5.62ms p(50)=6.62ms p(90)=8.23ms p(95)=8.63ms p(99)=9.67ms max=106.56ms
  k6m-ss-users-20261207-170043-1-j6hgq http_req_duration..............: avg=5.94ms p(50)=7.04ms p(90)=8.45ms p(95)=8.86ms p(99)=9.92ms max=115.37ms
  k6m-ss-users-20261207-170043-2-c4cjf http_req_duration..............: avg=5.71ms p(50)=6.68ms p(90)=8.38ms p(95)=8.84ms p(99)=9.95ms max=110.84ms
  k6m-ss-users-20261207-170043-3-h4fg2 http_req_duration..............: avg=5.55ms p(50)=6.54ms p(90)=8.07ms p(95)=8.43ms p(99)=9.34ms max=110.84ms
  k6m-ss-users-20261207-170043-4-qr7mj http_req_duration..............: avg=5.68ms p(50)=6.67ms p(90)=8.16ms p(95)=8.56ms p(99)=9.58ms max=115.05ms
  k6m-ss-users-20261207-170043-0-kkqmt http_req_failed................: 0.00% 0 out of 14715
  k6m-ss-users-20261207-170043-1-j6hgq http_req_failed................: 0.00% 0 out of 14698
  k6m-ss-users-20261207-170043-2-c4cjf http_req_failed................: 0.00% 0 out of 14707
  k6m-ss-users-20261207-170043-3-h4fg2 http_req_failed................: 0.00% 0 out of 14720
  k6m-ss-users-20261207-170043-4-qr7mj http_req_failed................: 0.00% 0 out of 14678
```

## Attack (k6)
```
  k6-ss-attack-flood-20261207-170145-7bvf5 http_req_duration..............: avg=900.32µs p(50)=585.91µs p(90)=881.25µs p(95)=2.61ms p(99)=8.46ms max=17.25ms
  k6-ss-attack-flood-20261207-170145-7bvf5 http_req_failed................: 94.66% 159037 out of 167994
```
