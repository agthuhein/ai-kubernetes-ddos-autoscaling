# SeatSurge Exp 4b - LUCID (public model) blocks, distributed flood (keep-alive)

```
experiment: SeatSurge Exp 4b - LUCID (public model) blocks, distributed flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v1 (model 10t-10n-public-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.244.2.0/24   legit range 10.244.1.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 32 pods x 25 req/s = 800 req/s (RATE=25 RAMP=180 DURATION=300, starts 60s after legit)
started: Wed  2 Dec 2026 20:57:13 CET
```

## Scaling (event-service)
```
max_replicas=3
time_to_max_s=235   (from legit start)
time_to_max_after_attack_s=175
pod_minutes=20.2
extra_pod_minutes=8.5   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  60s  attack start (32 pods x 25 req/s - keep-alive)
+ 402s  attack finished
+ 733s  legit traffic finished
+ 744s  run end
```

## Legit users DURING the attack (342 s window)
```
requests=33096.6   failed=19888.6
worst P95=12374.1 ms   worst P99=12604.7 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           246.7 of 73033.2  (0.3 %)
legit requests blocked (403, mistakes):  3624.6 of 71705.8  (5.1 %)
proxy could not reach the sidecar (polls): 41.0
k6 cross-check (attacker side): sent 75644.3, answered 200: 23976.6
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 80 (10 s each)   model per window: median 117 ms, max 26547 ms
delay after the end of a window until LUCID decided: median 2.6 s, max 142.2 s   <- detector fell behind real time
attack connections (samples) flagged: 2,895 of 64,799 (4.5%)
legit connections (samples) flagged:  9,173 of 67,093 (13.7%)
attacker IPs ever on the block list:  1 of 32   first listed 36 s after attack start (window start)
legit IPs ever on the block list:     4 of 10   (10.244.1.69, 10.244.1.70, 10.244.1.71, 10.244.1.73)
attack windows with an attacker IP on the list: 3 of 34
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  72390 requests, 31376 failed (43.34%)
Prometheus (approximate):       72633.4 requests, 31560.1 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261202-205853-3-cxrht http_req_duration..............: avg=2.33s p(50)=8.82ms p(90)=10s p(95)=10s p(99)=10.1s max=11.44s
  k6m-ss-users-20261202-205853-4-q8fl2 http_req_duration..............: avg=2.32s p(50)=7.44ms p(90)=10s p(95)=10.01s p(99)=10.15s max=15.1s 
  k6m-ss-users-20261202-205853-0-g66gg http_req_duration..............: avg=2.36s p(50)=8.67ms p(90)=10s p(95)=10s p(99)=10.11s max=12.2s
  k6m-ss-users-20261202-205853-1-c9fbp http_req_duration..............: avg=2.35s p(50)=7.97ms p(90)=10s p(95)=10s p(99)=10.08s max=11.35s
  k6m-ss-users-20261202-205853-2-sq2vw http_req_duration..............: avg=2.34s p(50)=7.8ms p(90)=10s p(95)=10s p(99)=10.17s max=16.1s 
  k6m-ss-users-20261202-205853-3-cxrht http_req_failed................: 38.40% 5572 out of 14507
  k6m-ss-users-20261202-205853-4-q8fl2 http_req_failed................: 46.52% 6722 out of 14448
  k6m-ss-users-20261202-205853-0-g66gg http_req_failed................: 46.60% 6757 out of 14500
  k6m-ss-users-20261202-205853-1-c9fbp http_req_failed................: 42.58% 6168 out of 14484
  k6m-ss-users-20261202-205853-2-sq2vw http_req_failed................: 42.60% 6157 out of 14451
```

## Attack (k6)
```
32 attacker pods, k6 totals: 75084 requests, 51580 failed (68.70%)
(per-pod k6 summaries are in k6-attack.log)
```
