# SeatSurge Exp 5b - LUCID (adapted model, re-check after 60s block) blocks, distributed flood (keep-alive)

```
experiment: SeatSurge Exp 5b - LUCID (adapted model, re-check after 60s block) blocks, distributed flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v2 (model 10t-10n-adapted-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=60 RECHECK=true TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.244.4.0/24   legit range 10.244.3.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 32 pods x 25 req/s = 800 req/s (RATE=25 RAMP=180 DURATION=300, starts 60s after legit)
started: Thu  3 Dec 2026 17:27:42 CET
```

## Scaling (event-service)
```
max_replicas=4
time_to_max_s=261   (from legit start)
time_to_max_after_attack_s=200
pod_minutes=29.2
extra_pod_minutes=17.1   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  61s  attack start (32 pods x 25 req/s - keep-alive)
+ 376s  attack finished
+ 729s  legit traffic finished
+ 739s  run end
```

## Legit users DURING the attack (315 s window)
```
requests=31750.1   failed=247.3
worst P95=10001.1 ms   worst P99=10001.1 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           97766.8 of 161077.6  (60.7 %)
legit requests blocked (403, mistakes):  29254.0 of 73190.1  (40.0 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 162981.3, answered 200: 62967.5
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 80 (10 s each)   model per window: median 26 ms, max 1319 ms
delay after the end of a window until LUCID decided: median 1.5 s, max 38.8 s   <- detector fell behind real time
attack connections (samples) flagged: 30,821 of 45,692 (67.5%)
legit connections (samples) flagged:  10,772 of 17,904 (60.2%)
attacker IPs ever on the block list:  32 of 32   first listed 5 s after attack start (window start)
legit IPs ever on the block list:     5 of 10   (10.244.3.19, 10.244.3.20, 10.244.3.21, 10.244.3.22, 10.244.3.23)
attack windows with an attacker IP on the list: 25 of 31
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  72857 requests, 29396 failed (40.35%)
Prometheus (approximate):       73178.9 requests, 29595.6 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261203-172921-1-qwjkw http_req_duration..............: avg=115.09ms p(50)=1.47ms p(90)=8.89ms p(95)=112.93ms p(99)=4.02s max=9.28s
  k6m-ss-users-20261203-172921-2-44h29 http_req_duration..............: avg=117.07ms p(50)=1.45ms p(90)=8.12ms p(95)=103.41ms p(99)=4.04s max=10s 
  k6m-ss-users-20261203-172921-3-lhjfq http_req_duration..............: avg=111.03ms p(50)=1.63ms p(90)=9.21ms p(95)=118.07ms p(99)=3.88s max=9.25s
  k6m-ss-users-20261203-172921-4-z7mmb http_req_duration..............: avg=114.85ms p(50)=1.56ms p(90)=9.39ms p(95)=99.6ms p(99)=4.04s max=10s 
  k6m-ss-users-20261203-172921-0-gxv4b http_req_duration..............: avg=113.88ms p(50)=1.43ms p(90)=8.84ms p(95)=113.77ms p(99)=3.91s max=9.77s
  k6m-ss-users-20261203-172921-1-qwjkw http_req_failed................: 40.53% 5909 out of 14579
  k6m-ss-users-20261203-172921-2-44h29 http_req_failed................: 40.56% 5917 out of 14585
  k6m-ss-users-20261203-172921-3-lhjfq http_req_failed................: 39.39% 5734 out of 14556
  k6m-ss-users-20261203-172921-4-z7mmb http_req_failed................: 40.63% 5921 out of 14572
  k6m-ss-users-20261203-172921-0-gxv4b http_req_failed................: 40.61% 5915 out of 14565
```

## Attack (k6)
```
32 attacker pods, k6 totals: 160549 requests, 98773 failed (61.52%)
(per-pod k6 summaries are in k6-attack.log)
```
