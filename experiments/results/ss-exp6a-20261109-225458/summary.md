# SeatSurge Exp 6a - Rate limit 30 req/s per IP, concentrated flood (1 IP)

```
experiment: SeatSurge Exp 6a - Rate limit 30 req/s per IP, concentrated flood (1 IP)
target: event-service pods
hpa: passed   target: 200 req/s per pod   rate_limit: 30 req/s per IP (burst 60)   block_attack: false
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 1 pod x 800 req/s = 800 req/s (RATE=800 RAMP=180 DURATION=300, starts 60s after legit)
started: Mon Nov  9 22:54:58 CET 2026
```

## Scaling (event-service)
```
max_replicas=1
time_to_max_s=n/a   (never scaled)
pod_minutes=12.2
extra_pod_minutes=0.0   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  60s  attack start (1 pod x 800 req/s)
+ 366s  attack finished
+ 731s  legit traffic finished
+ 742s  run end
```

## Legit users DURING the attack (306 s window)
```
requests=31185.1   failed=0.0
worst P95=101.2 ms   worst P99=114.2 ms   (worst moment during the attack, worst of all legit IPs)
```

## Rate limiter (whole run, counted by the proxy)
```
legit requests limited (429, wrongly limited):  0.0 of 73687.8
attack requests limited (429):                  159078.3 of 168037.4
attack requests that passed the limit:          8959.1
k6 cross-check (attacker side): sent 169444.1, answered 200: 9031.8
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73524 requests, 0 failed (0.00%)
Prometheus (approximate):       73525.5 requests, 0.0 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261109-225637-3-pchxm http_req_duration..............: avg=2.37ms p(50)=2.5ms p(90)=3.45ms p(95)=3.93ms p(99)=6.66ms max=117.51ms
  k6m-ss-users-20261109-225637-4-6vqdc http_req_duration..............: avg=2.35ms p(50)=2.49ms p(90)=3.47ms p(95)=4.01ms p(99)=7.06ms max=117.86ms
  k6m-ss-users-20261109-225637-0-mvr45 http_req_duration..............: avg=2.33ms p(50)=2.49ms p(90)=3.42ms p(95)=3.93ms p(99)=6.84ms max=91.57ms
  k6m-ss-users-20261109-225637-1-zqwdk http_req_duration..............: avg=2.61ms p(50)=2.63ms p(90)=3.87ms p(95)=4.43ms p(99)=7.13ms max=119.72ms
  k6m-ss-users-20261109-225637-2-bj8bm http_req_duration..............: avg=2.32ms p(50)=2.44ms p(90)=3.39ms p(95)=3.86ms p(99)=6.82ms max=111.98ms
  k6m-ss-users-20261109-225637-3-pchxm http_req_failed................: 0.00% 0 out of 14694
  k6m-ss-users-20261109-225637-4-6vqdc http_req_failed................: 0.00% 0 out of 14709
  k6m-ss-users-20261109-225637-0-mvr45 http_req_failed................: 0.00% 0 out of 14688
  k6m-ss-users-20261109-225637-1-zqwdk http_req_failed................: 0.00% 0 out of 14718
  k6m-ss-users-20261109-225637-2-bj8bm http_req_failed................: 0.00% 0 out of 14715
```

## Attack (k6)
```
  k6-ss-attack-flood-20261109-225737-r7rpg http_req_duration..............: avg=262.19µs p(50)=104.04µs p(90)=187.33µs p(95)=790.83µs p(99)=3.11ms max=113.26ms
  k6-ss-attack-flood-20261109-225737-r7rpg http_req_failed................: 94.66% 159042 out of 167999
```
