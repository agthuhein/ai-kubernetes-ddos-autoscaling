# SeatSurge Exp 5a - LUCID (clean model), concentrated flood (keep-alive)

```
experiment: SeatSurge Exp 5a - LUCID (clean model), concentrated flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v3 (model 10t-10n-clean-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 RECHECK=false TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.244.1.0/24   legit range 10.244.4.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 1 pod x 800 req/s = 800 req/s (RATE=800 RAMP=180 DURATION=300, starts 60s after legit)
started: Sun  6 Dec 2026 19:07:20 CET
```

## Scaling (event-service)
```
max_replicas=2
time_to_max_s=128   (from legit start)
time_to_max_after_attack_s=68
pod_minutes=14.5
extra_pod_minutes=2.4   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  60s  attack start (1 pod x 800 req/s - keep-alive)
+ 374s  attack finished
+ 729s  legit traffic finished
+ 739s  run end
```

## Legit users DURING the attack (314 s window)
```
requests=32101.9   failed=3286.3
worst P95=2814.2 ms   worst P99=2814.2 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           156651.4 of 168455.8  (93.0 %)
legit requests blocked (403, mistakes):  3008.3 of 73788.5  (4.1 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 170055.9, answered 200: 12304.7
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 80 (10 s each)   model per window: median 19 ms, max 446 ms
delay after the end of a window until LUCID decided: median 2.1 s, max 6.8 s
attack connections (samples) flagged: 4,742 of 6,021 (78.8%)
legit connections (samples) flagged:  370 of 8,450 (4.4%)
attacker IPs ever on the block list:  1 of 1   first listed -5 s after attack start (window start)
legit IPs ever on the block list:     5 of 10   (10.244.4.29, 10.244.4.30, 10.244.4.31, 10.244.4.32, 10.244.4.33)
attack windows with an attacker IP on the list: 27 of 31
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73447 requests, 3092 failed (4.21%)
Prometheus (approximate):       73624.0 requests, 3286.3 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261206-190900-2-lkfbg http_req_duration..............: avg=15.92ms p(50)=3.83ms p(90)=11.61ms p(95)=21.65ms p(99)=169.35ms max=2.81s
  k6m-ss-users-20261206-190900-3-lngb9 http_req_duration..............: avg=16.93ms p(50)=3.95ms p(90)=12.19ms p(95)=24ms p(99)=162.16ms max=2.42s
  k6m-ss-users-20261206-190900-4-c7x2c http_req_duration..............: avg=16.24ms p(50)=3.89ms p(90)=12.74ms p(95)=24.42ms p(99)=148.61ms max=2.01s
  k6m-ss-users-20261206-190900-0-5xknh http_req_duration..............: avg=15.86ms p(50)=3.81ms p(90)=11.65ms p(95)=21.97ms p(99)=158.48ms max=2.61s
  k6m-ss-users-20261206-190900-1-m7bs8 http_req_duration..............: avg=15.65ms p(50)=4.11ms p(90)=12.59ms p(95)=23.75ms p(99)=143.36ms max=3.05s
  k6m-ss-users-20261206-190900-2-lkfbg http_req_failed................: 4.21% 620 out of 14706
  k6m-ss-users-20261206-190900-3-lngb9 http_req_failed................: 4.23% 621 out of 14680
  k6m-ss-users-20261206-190900-4-c7x2c http_req_failed................: 4.22% 621 out of 14701
  k6m-ss-users-20261206-190900-0-5xknh http_req_failed................: 4.19% 616 out of 14699
  k6m-ss-users-20261206-190900-1-m7bs8 http_req_failed................: 4.18% 614 out of 14661
```

## Attack (k6)
```
  k6-ss-attack-flood-20261206-191000-jbw9m http_req_duration..............: avg=1.49ms p(50)=227.33µs p(90)=1.74ms p(95)=4.45ms p(99)=21.28ms max=447.86ms
  k6-ss-attack-flood-20261206-191000-jbw9m http_req_failed................: 92.99% 156221 out of 167993
```
