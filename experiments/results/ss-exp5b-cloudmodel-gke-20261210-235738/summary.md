# SeatSurge Exp 5b - LUCID (cloud model), distributed flood (keep-alive)

```
experiment: SeatSurge Exp 5b - LUCID (cloud model), distributed flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v4 (model 10t-10n-cloud-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 RECHECK=false TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.28.3.0/24   legit range 10.28.2.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 32 pods x 25 req/s = 800 req/s (RATE=25 RAMP=180 DURATION=300, starts 60s after legit)
started: Thu 10 Dec 2026 23:57:39 CET
```

## Scaling (event-service)
```
max_replicas=5
time_to_max_s=320   (from legit start)
time_to_max_after_attack_s=258
pod_minutes=32.0
extra_pod_minutes=20.8   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  62s  attack start (32 pods x 25 req/s - keep-alive)
+ 385s  attack finished
+ 727s  legit traffic finished
+ 738s  run end
```

## Legit users DURING the attack (323 s window)
```
requests=32875.3   failed=42.0
worst P95=5542.3 ms   worst P99=5784.8 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           19919.3 of 160492.7  (12.4 %)
legit requests blocked (403, mistakes):  0.0 of 73781.9  (0.0 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 162487.0, answered 200: 141805.5
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 80 (10 s each)   model per window: median 65 ms, max 1308 ms
delay after the end of a window until LUCID decided: median 2.2 s, max 23.4 s   <- detector fell behind real time
attack connections (samples) flagged: 10,902 of 45,839 (23.8%)
legit connections (samples) flagged:  1,043 of 21,548 (4.8%)
attacker IPs ever on the block list:  32 of 32   first listed 7 s after attack start (window start)
legit IPs ever on the block list:     3 of 10   (10.28.2.61, 10.28.2.62, 10.28.2.65)
attack windows with an attacker IP on the list: 12 of 32
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73482 requests, 291 failed (0.40%)
Prometheus (approximate):       73391.8 requests, 212.6 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261210-235926-1-csfpz http_req_duration..............: avg=475.21ms p(50)=9.23ms p(90)=2.04s p(95)=3.25s p(99)=3.9s max=5.71s
  k6m-ss-users-20261210-235926-2-p2fsk http_req_duration..............: avg=467.7ms p(50)=8.97ms p(90)=2.01s p(95)=3.23s p(99)=3.9s max=5.49s
  k6m-ss-users-20261210-235926-3-zqfrp http_req_duration..............: avg=475.22ms p(50)=9.39ms p(90)=2.01s p(95)=3.24s p(99)=3.91s max=5.75s
  k6m-ss-users-20261210-235926-4-vr996 http_req_duration..............: avg=473.39ms p(50)=9.23ms p(90)=2.01s p(95)=3.22s p(99)=3.91s max=5.18s
  k6m-ss-users-20261210-235926-0-9dj9s http_req_duration..............: avg=476.72ms p(50)=9.08ms p(90)=2.01s p(95)=3.24s p(99)=3.89s max=5.48s
  k6m-ss-users-20261210-235926-1-csfpz http_req_failed................: 0.44% 65 out of 14685
  k6m-ss-users-20261210-235926-2-p2fsk http_req_failed................: 0.33% 49 out of 14714
  k6m-ss-users-20261210-235926-3-zqfrp http_req_failed................: 0.38% 57 out of 14690
  k6m-ss-users-20261210-235926-4-vr996 http_req_failed................: 0.42% 62 out of 14718
  k6m-ss-users-20261210-235926-0-9dj9s http_req_failed................: 0.39% 58 out of 14675
```

## Attack (k6)
```
32 attacker pods, k6 totals: 160321 requests, 20012 failed (12.48%)
(per-pod k6 summaries are in k6-attack.log)
```
