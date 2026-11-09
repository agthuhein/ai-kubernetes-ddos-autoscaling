# SeatSurge Exp 6a - Rate limit 30 req/s per IP, concentrated flood (1 IP)

```
experiment: SeatSurge Exp 6a - Rate limit 30 req/s per IP, concentrated flood (1 IP)
target: event-service pods
hpa: passed   target: 200 req/s per pod   rate_limit: 30 req/s per IP (burst 60)   block_attack: false
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 1 pod x 800 req/s = 800 req/s (RATE=800 RAMP=180 DURATION=300, starts 60s after legit)
started: Mon Nov  9 22:16:42 CET 2026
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
+ 741s  run end
```

## Legit users DURING the attack (306 s window)
```
requests=31207.1   failed=0.0
worst P95=109.4 ms   worst P99=149.9 ms   (worst moment during the attack, worst of all legit IPs)
```

## Rate limiter (whole run, counted by the proxy)
```
legit requests limited (429, wrongly limited):  0.0 of 73836.0
attack requests limited (429):                  159385.0 of 168361.3
attack requests that passed the limit:          8976.3
k6 cross-check (attacker side): sent 169443.5, answered 200: 9031.3
```

## Legit users (whole run): 73598.5 requests, 0.0 failed
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261109-221820-1-ggm4b http_req_duration..............: avg=2.22ms p(50)=2.4ms p(90)=3.33ms p(95)=3.75ms p(99)=5.5ms max=102.62ms
  k6m-ss-users-20261109-221820-2-2qhf6 http_req_duration..............: avg=2.21ms p(50)=2.36ms p(90)=3.33ms p(95)=3.93ms p(99)=6.34ms max=102.48ms
  k6m-ss-users-20261109-221820-3-s2n6n http_req_duration..............: avg=2.18ms p(50)=2.4ms p(90)=3.29ms p(95)=3.71ms p(99)=5.47ms max=55.58ms
  k6m-ss-users-20261109-221820-4-qb4xr http_req_duration..............: avg=2.37ms p(50)=2.54ms p(90)=3.64ms p(95)=4.1ms p(99)=5.83ms max=105.46ms
  k6m-ss-users-20261109-221820-0-pzkjd http_req_duration..............: avg=2.27ms p(50)=2.46ms p(90)=3.44ms p(95)=3.9ms p(99)=5.73ms max=57.71ms
  k6m-ss-users-20261109-221820-1-ggm4b http_req_failed................: 0.00% 0 out of 14713
  k6m-ss-users-20261109-221820-2-2qhf6 http_req_failed................: 0.00% 0 out of 14719
  k6m-ss-users-20261109-221820-3-s2n6n http_req_failed................: 0.00% 0 out of 14727
  k6m-ss-users-20261109-221820-4-qb4xr http_req_failed................: 0.00% 0 out of 14698
  k6m-ss-users-20261109-221820-0-pzkjd http_req_failed................: 0.00% 0 out of 14714
```

## Attack (k6)
```
  k6-ss-attack-flood-20261109-221920-9x2sz http_req_duration..............: avg=217.68µs p(50)=101µs p(90)=167.46µs p(95)=726.5µs p(99)=2.9ms max=37.54ms
  k6-ss-attack-flood-20261109-221920-9x2sz http_req_failed................: 94.66% 159042 out of 167999
```
