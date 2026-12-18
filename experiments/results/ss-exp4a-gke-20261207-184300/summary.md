# SeatSurge Exp 4a - LUCID (public model), concentrated flood (keep-alive)

```
experiment: SeatSurge Exp 4a - LUCID (public model), concentrated flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v1 (model 10t-10n-public-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 RECHECK=false TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.24.3.0/24   legit range 10.24.2.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 1 pod x 800 req/s = 800 req/s (RATE=800 RAMP=180 DURATION=300, starts 60s after legit)
started: Mon  7 Dec 2026 18:43:02 CET
```

## Scaling (event-service)
```
max_replicas=5
time_to_max_s=264   (from legit start)
time_to_max_after_attack_s=202
pod_minutes=33.9
extra_pod_minutes=22.9   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  62s  attack start (1 pod x 800 req/s - keep-alive)
+ 371s  attack finished
+ 731s  legit traffic finished
+ 743s  run end
```

## Legit users DURING the attack (309 s window)
```
requests=31521.2   failed=0.0
worst P95=4047.0 ms   worst P99=4047.0 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           0.0 of 167719.7  (0.0 %)
legit requests blocked (403, mistakes):  0.0 of 73819.1  (0.0 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 168837.9, answered 200: 168837.9
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 80 (10 s each)   model per window: median 16 ms, max 313 ms
delay after the end of a window until LUCID decided: median 2.1 s, max 17.4 s   <- detector fell behind real time
attack connections (samples) flagged: 423 of 13,583 (3.1%)
legit connections (samples) flagged:  74 of 8,474 (0.9%)
attacker IPs ever on the block list:  0 of 1
legit IPs ever on the block list:     0 of 10
attack windows with an attacker IP on the list: 0 of 31
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73521 requests, 241 failed (0.33%)
Prometheus (approximate):       73418.2 requests, 152.1 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261207-184445-0-l7tcj http_req_duration..............: avg=57.01ms p(50)=6.51ms p(90)=10.82ms p(95)=61ms p(99)=2s max=3.91s
  k6m-ss-users-20261207-184445-1-flct4 http_req_duration..............: avg=54.92ms p(50)=6.41ms p(90)=9.85ms p(95)=58.1ms p(99)=2s max=3.92s
  k6m-ss-users-20261207-184445-2-5q2tr http_req_duration..............: avg=59.32ms p(50)=6.61ms p(90)=9.84ms p(95)=62.37ms p(99)=2s max=3.93s
  k6m-ss-users-20261207-184445-3-g7nns http_req_duration..............: avg=57.7ms p(50)=6.61ms p(90)=10.49ms p(95)=61.92ms p(99)=2s max=3.98s
  k6m-ss-users-20261207-184445-4-jwnmh http_req_duration..............: avg=57.02ms p(50)=6.28ms p(90)=9.72ms p(95)=66.72ms p(99)=2s max=4.04s
  k6m-ss-users-20261207-184445-0-l7tcj http_req_failed................: 0.31% 47 out of 14691
  k6m-ss-users-20261207-184445-1-flct4 http_req_failed................: 0.32% 48 out of 14701
  k6m-ss-users-20261207-184445-2-5q2tr http_req_failed................: 0.34% 50 out of 14699
  k6m-ss-users-20261207-184445-3-g7nns http_req_failed................: 0.33% 49 out of 14725
  k6m-ss-users-20261207-184445-4-jwnmh http_req_failed................: 0.31% 47 out of 14705
```

## Attack (k6)
```
  k6-ss-attack-flood-20261207-184547-bwdwc http_req_duration..............: avg=107.39ms p(50)=7.99ms p(90)=77.16ms p(95)=887.06ms p(99)=1.94s max=3.97s
  k6-ss-attack-flood-20261207-184547-bwdwc http_req_failed................: 0.00% 4 out of 167447
  k6-ss-attack-flood-20261207-184547-bwdwc dropped_iterations.............: 550 1.833258/s
```
