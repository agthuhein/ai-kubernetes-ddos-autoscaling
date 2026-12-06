# SeatSurge Exp 4a - LUCID (public model) blocks, concentrated flood (keep-alive)

```
experiment: SeatSurge Exp 4a - LUCID (public model) blocks, concentrated flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v1 (model 10t-10n-public-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.244.2.0/24   legit range 10.244.1.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 1 pod x 800 req/s = 800 req/s (RATE=800 RAMP=180 DURATION=300, starts 60s after legit)
started: Wed  2 Dec 2026 19:58:07 CET
```

## Scaling (event-service)
```
max_replicas=5
time_to_max_s=261   (from legit start)
time_to_max_after_attack_s=200
pod_minutes=37.6
extra_pod_minutes=25.4   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  61s  attack start (1 pod x 800 req/s - keep-alive)
+ 372s  attack finished
+ 733s  legit traffic finished
+ 743s  run end
```

## Legit users DURING the attack (311 s window)
```
requests=31753.2   failed=0.0
worst P95=119.9 ms   worst P99=363.2 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           0.0 of 168846.5  (0.0 %)
legit requests blocked (403, mistakes):  0.0 of 74089.3  (0.0 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 169398.5, answered 200: 169398.5
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 81 (10 s each)   model per window: median 11 ms, max 114 ms
delay after the end of a window until LUCID decided: median 1.7 s, max 12.0 s   <- detector fell behind real time
attack connections (samples) flagged: 0 of 6,042 (0.0%)
legit connections (samples) flagged:  25 of 7,960 (0.3%)
attacker IPs ever on the block list:  0 of 1
legit IPs ever on the block list:     0 of 10
attack windows with an attacker IP on the list: 0 of 31
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73565 requests, 233 failed (0.32%)
Prometheus (approximate):       73454.8 requests, 148.4 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261202-195945-0-k4hr4 http_req_duration..............: avg=23.88ms p(50)=3.55ms p(90)=9.96ms p(95)=23.96ms p(99)=228.19ms max=2.02s
  k6m-ss-users-20261202-195945-1-grlbx http_req_duration..............: avg=23.58ms p(50)=3.24ms p(90)=8.81ms p(95)=27.7ms p(99)=229.02ms max=2.02s
  k6m-ss-users-20261202-195945-2-5crbr http_req_duration..............: avg=21.77ms p(50)=3.27ms p(90)=9.54ms p(95)=25.14ms p(99)=202.11ms max=2.02s
  k6m-ss-users-20261202-195945-3-4jsg5 http_req_duration..............: avg=23.28ms p(50)=3.72ms p(90)=9.98ms p(95)=22.3ms p(99)=216.82ms max=2.02s
  k6m-ss-users-20261202-195945-4-tp5fc http_req_duration..............: avg=25.66ms p(50)=3.57ms p(90)=10.15ms p(95)=25.12ms p(99)=323.77ms max=2.02s
  k6m-ss-users-20261202-195945-0-k4hr4 http_req_failed................: 0.30% 45 out of 14708
  k6m-ss-users-20261202-195945-1-grlbx http_req_failed................: 0.32% 47 out of 14685
  k6m-ss-users-20261202-195945-2-5crbr http_req_failed................: 0.29% 44 out of 14723
  k6m-ss-users-20261202-195945-3-4jsg5 http_req_failed................: 0.28% 42 out of 14729
  k6m-ss-users-20261202-195945-4-tp5fc http_req_failed................: 0.37% 55 out of 14720
```

## Attack (k6)
```
  k6-ss-attack-flood-20261202-200046-4m4ft http_req_duration..............: avg=14.75ms p(50)=3.95ms p(90)=32.85ms p(95)=75.3ms p(99)=197.65ms max=825.02ms
  k6-ss-attack-flood-20261202-200046-4m4ft http_req_failed................: 0.00% 0 out of 167999
```
