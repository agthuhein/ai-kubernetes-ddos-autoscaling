# SeatSurge Exp 5b - LUCID (adapted model), distributed flood (keep-alive)

```
experiment: SeatSurge Exp 5b - LUCID (adapted model), distributed flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v2 (model 10t-10n-adapted-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 RECHECK=false TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.24.3.0/24   legit range 10.24.2.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 32 pods x 25 req/s = 800 req/s (RATE=25 RAMP=180 DURATION=300, starts 60s after legit)
started: Mon  7 Dec 2026 20:32:18 CET
```

## Scaling (event-service)
```
max_replicas=5
time_to_max_s=296   (from legit start)
time_to_max_after_attack_s=234
pod_minutes=28.9
extra_pod_minutes=18.1   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  62s  attack start (32 pods x 25 req/s - keep-alive)
+ 376s  attack finished
+ 728s  legit traffic finished
+ 739s  run end
```

## Legit users DURING the attack (314 s window)
```
requests=32030.9   failed=0.0
worst P95=106.3 ms   worst P99=2008.2 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           59832.6 of 168989.2  (35.4 %)
legit requests blocked (403, mistakes):  0.0 of 74349.5  (0.0 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 170470.3, answered 200: 109719.1
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 79 (10 s each)   model per window: median 17 ms, max 458 ms
delay after the end of a window until LUCID decided: median 2.1 s, max 17.2 s   <- detector fell behind real time
attack connections (samples) flagged: 13,279 of 45,566 (29.1%)
legit connections (samples) flagged:  1,594 of 8,080 (19.7%)
attacker IPs ever on the block list:  32 of 32   first listed 91 s after attack start (window start)
legit IPs ever on the block list:     1 of 10   (10.24.2.157)
attack windows with an attacker IP on the list: 21 of 32
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73544 requests, 239 failed (0.32%)
Prometheus (approximate):       73444.7 requests, 154.5 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261207-203403-0-96xn8 http_req_duration..............: avg=54.5ms p(50)=6.94ms p(90)=9.66ms p(95)=39.18ms p(99)=2s max=2.38s
  k6m-ss-users-20261207-203403-1-8wm89 http_req_duration..............: avg=50.85ms p(50)=7.12ms p(90)=9.73ms p(95)=36.88ms p(99)=2s max=2.55s
  k6m-ss-users-20261207-203403-2-l2lpb http_req_duration..............: avg=51.16ms p(50)=7.13ms p(90)=9.77ms p(95)=25.94ms p(99)=2s max=2.71s
  k6m-ss-users-20261207-203403-3-wxwds http_req_duration..............: avg=51.92ms p(50)=6.86ms p(90)=9.63ms p(95)=24.14ms p(99)=2s max=2.62s
  k6m-ss-users-20261207-203403-4-n5fcp http_req_duration..............: avg=51.08ms p(50)=6.73ms p(90)=9.46ms p(95)=37.68ms p(99)=2s max=2.23s
  k6m-ss-users-20261207-203403-0-96xn8 http_req_failed................: 0.36% 54 out of 14719
  k6m-ss-users-20261207-203403-1-8wm89 http_req_failed................: 0.30% 45 out of 14710
  k6m-ss-users-20261207-203403-2-l2lpb http_req_failed................: 0.28% 42 out of 14718
  k6m-ss-users-20261207-203403-3-wxwds http_req_failed................: 0.33% 49 out of 14694
  k6m-ss-users-20261207-203403-4-n5fcp http_req_failed................: 0.33% 49 out of 14703
```

## Attack (k6)
```
32 attacker pods, k6 totals: 167968 requests, 59471 failed (35.41%)
(per-pod k6 summaries are in k6-attack.log)
```
