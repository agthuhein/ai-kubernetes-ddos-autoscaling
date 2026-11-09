# SeatSurge Exp 6a - Rate limit 30 req/s per IP, concentrated flood (1 IP)

```
experiment: SeatSurge Exp 6a - Rate limit 30 req/s per IP, concentrated flood (1 IP)
target: event-service pods
hpa: passed   target: 200 req/s per pod   rate_limit: 30 req/s per IP (burst 60)   block_attack: false
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 1 pod x 800 req/s = 800 req/s (RATE=800 RAMP=180 DURATION=300, starts 60s after legit)
started: Mon Nov  9 21:31:24 CET 2026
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
requests=0.0   failed=0.0
worst P95=? ms   worst P99=? ms   (worst moment during the attack, worst of all legit IPs)
```

## Rate limiter (whole run)
```
legit requests limited (429, wrongly limited):  0.0 of 0.0
attack requests limited (429):                  160412.3 of 169443.1
attack requests that passed the limit:          9030.8   (answered 200: 9030.8)
```

## Legit users (whole run): 0.0 requests, 0.0 failed
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261109-213303-3-d5wgm http_req_duration..............: avg=3.29ms p(50)=2.54ms p(90)=3.46ms p(95)=4.11ms p(99)=12.53ms max=900.28ms
  k6m-ss-users-20261109-213303-4-s9plg http_req_duration..............: avg=3.24ms p(50)=2.51ms p(90)=3.43ms p(95)=4.06ms p(99)=11.77ms max=827.42ms
  k6m-ss-users-20261109-213303-0-n5lzw http_req_duration..............: avg=3.34ms p(50)=2.52ms p(90)=3.59ms p(95)=4.21ms p(99)=12.05ms max=744.17ms
  k6m-ss-users-20261109-213303-1-d8nzc http_req_duration..............: avg=3.49ms p(50)=2.57ms p(90)=3.69ms p(95)=4.23ms p(99)=12.71ms max=862.65ms
  k6m-ss-users-20261109-213303-2-bxbpm http_req_duration..............: avg=3.37ms p(50)=2.61ms p(90)=3.56ms p(95)=4.24ms p(99)=11.93ms max=953.88ms
  k6m-ss-users-20261109-213303-3-d5wgm http_req_failed................: 0.00% 0 out of 14703
  k6m-ss-users-20261109-213303-4-s9plg http_req_failed................: 0.00% 0 out of 14698
  k6m-ss-users-20261109-213303-0-n5lzw http_req_failed................: 0.00% 0 out of 14744
  k6m-ss-users-20261109-213303-1-d8nzc http_req_failed................: 0.00% 0 out of 14690
  k6m-ss-users-20261109-213303-2-bxbpm http_req_failed................: 0.00% 0 out of 14725
```

## Attack (k6)
```
  k6-ss-attack-flood-20261109-213403-7qssj http_req_duration..............: avg=623.9µs p(50)=101.75µs p(90)=240.71µs p(95)=980.27µs p(99)=3.68ms max=901.36ms
  k6-ss-attack-flood-20261109-213403-7qssj http_req_failed................: 94.66% 159042 out of 167999
```
