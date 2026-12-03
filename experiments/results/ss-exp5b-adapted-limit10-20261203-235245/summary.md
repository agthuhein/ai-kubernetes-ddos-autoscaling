# SeatSurge Exp 5b - LUCID (adapted model, limit 10 req/s instead of block), distributed flood (keep-alive)

```
experiment: SeatSurge Exp 5b - LUCID (adapted model, limit 10 req/s instead of block), distributed flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v2 (model 10t-10n-adapted-v1), action limit to 10 req/s per listed IP (429)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 RECHECK=false TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.244.4.0/24   legit range 10.244.3.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 32 pods x 25 req/s = 800 req/s (RATE=25 RAMP=180 DURATION=300, starts 60s after legit)
started: Thu  3 Dec 2026 23:52:45 CET
```

## Scaling (event-service)
```
max_replicas=3
time_to_max_s=187   (from legit start)
time_to_max_after_attack_s=126
pod_minutes=19.4
extra_pod_minutes=7.5   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  61s  attack start (32 pods x 25 req/s - keep-alive)
+ 398s  attack finished
+ 733s  legit traffic finished
+ 744s  run end
```

## Legit users DURING the attack (337 s window)
```
requests=32083.2   failed=19659.4
worst P95=10422.5 ms   worst P99=10668.0 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests from listed IPs:          28160.6 of 71611.6  (39.3 %)
  of these limited (429):                 1080.1  (1.5 % of all attack requests stopped)
legit requests from listed IPs (mistakes): 18989.7 of 72975.4  (26.0 %)
  of these limited (429):                 8749.8  (12.0 % of all legit requests stopped)
proxy could not reach the sidecar (polls): 41.0
k6 cross-check (attacker side): sent 71572.1, answered 200: 34000.7
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 79 (10 s each)   model per window: median 81 ms, max 29036 ms
delay after the end of a window until LUCID decided: median 2.2 s, max 89.9 s   <- detector fell behind real time
attack connections (samples) flagged: 42,110 of 65,842 (64.0%)
legit connections (samples) flagged:  17,309 of 60,878 (28.4%)
attacker IPs ever on the block list:  32 of 32   first listed 3 s after attack start (window start)
legit IPs ever on the block list:     5 of 10   (10.244.3.149, 10.244.3.150, 10.244.3.151, 10.244.3.152, 10.244.3.153)
attack windows with an attacker IP on the list: 26 of 33
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  72724 requests, 24120 failed (33.17%)
Prometheus (approximate):       72557.1 requests, 24022.5 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261203-235428-0-9568r http_req_duration..............: avg=1.92s p(50)=4.78ms p(90)=10s p(95)=10s p(99)=10.05s max=10.64s
  k6m-ss-users-20261203-235428-1-lvvj7 http_req_duration..............: avg=1.91s p(50)=5.07ms p(90)=10s p(95)=10s p(99)=10.06s max=10.74s
  k6m-ss-users-20261203-235428-2-gsfzk http_req_duration..............: avg=1.91s p(50)=5.11ms p(90)=10s p(95)=10s p(99)=10.07s max=11.09s
  k6m-ss-users-20261203-235428-3-cslv9 http_req_duration..............: avg=1.9s p(50)=4.7ms p(90)=10s p(95)=10s p(99)=10.07s max=10.74s
  k6m-ss-users-20261203-235428-4-22k97 http_req_duration..............: avg=1.95s p(50)=4.93ms p(90)=10s p(95)=10s p(99)=10.11s max=10.97s
  k6m-ss-users-20261203-235428-0-9568r http_req_failed................: 32.52% 4734 out of 14555
  k6m-ss-users-20261203-235428-1-lvvj7 http_req_failed................: 32.25% 4694 out of 14551
  k6m-ss-users-20261203-235428-2-gsfzk http_req_failed................: 32.28% 4705 out of 14572
  k6m-ss-users-20261203-235428-3-cslv9 http_req_failed................: 37.57% 5463 out of 14540
  k6m-ss-users-20261203-235428-4-22k97 http_req_failed................: 31.18% 4524 out of 14506
```

## Attack (k6)
```
32 attacker pods, k6 totals: 71711 requests, 38271 failed (53.37%)
(per-pod k6 summaries are in k6-attack.log)
```
