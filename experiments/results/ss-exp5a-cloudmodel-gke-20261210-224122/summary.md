# SeatSurge Exp 5a - LUCID (cloud model), concentrated flood (keep-alive)

```
experiment: SeatSurge Exp 5a - LUCID (cloud model), concentrated flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v4 (model 10t-10n-cloud-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 RECHECK=false TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.28.3.0/24   legit range 10.28.2.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 1 pod x 800 req/s = 800 req/s (RATE=800 RAMP=180 DURATION=300, starts 60s after legit)
started: Thu 10 Dec 2026 22:41:23 CET
```

## Scaling (event-service)
```
max_replicas=1
time_to_max_s=n/a   (never scaled)
pod_minutes=11.3
extra_pod_minutes=0.0   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  62s  attack start (1 pod x 800 req/s - keep-alive)
+ 375s  attack finished
+ 736s  legit traffic finished
+ 748s  run end
```

## Legit users DURING the attack (313 s window)
```
requests=31912.5   failed=0.0
worst P95=131.1 ms   worst P99=157.7 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           168396.1 of 168419.1  (100.0 %)
legit requests blocked (403, mistakes):  0.0 of 73819.1  (0.0 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 169373.5, answered 200: 0.0
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 81 (10 s each)   model per window: median 13 ms, max 42 ms
delay after the end of a window until LUCID decided: median 2.1 s, max 3.8 s
attack connections (samples) flagged: 5,509 of 6,004 (91.8%)
legit connections (samples) flagged:  120 of 7,884 (1.5%)
attacker IPs ever on the block list:  1 of 1   first listed -4 s after attack start (window start)
legit IPs ever on the block list:     5 of 10   (10.28.2.10, 10.28.2.6, 10.28.2.7, 10.28.2.8, 10.28.2.9)
attack windows with an attacker IP on the list: 31 of 31
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73523 requests, 0 failed (0.00%)
Prometheus (approximate):       73523.7 requests, 0.0 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261210-224315-1-pppxg http_req_duration..............: avg=7.28ms p(50)=8.24ms p(90)=10.45ms p(95)=11.06ms p(99)=13.36ms max=166.22ms
  k6m-ss-users-20261210-224315-2-6bs5p http_req_duration..............: avg=7.1ms p(50)=8.03ms p(90)=10.25ms p(95)=10.93ms p(99)=13.22ms max=133.19ms
  k6m-ss-users-20261210-224315-3-8lggr http_req_duration..............: avg=7.37ms p(50)=8.18ms p(90)=10.52ms p(95)=11.25ms p(99)=13.62ms max=135.86ms
  k6m-ss-users-20261210-224315-4-zv9c8 http_req_duration..............: avg=7.1ms p(50)=8.05ms p(90)=10.21ms p(95)=10.8ms p(99)=13.01ms max=112.86ms
  k6m-ss-users-20261210-224315-0-d7vzx http_req_duration..............: avg=6.78ms p(50)=7.63ms p(90)=9.74ms p(95)=10.41ms p(99)=13.22ms max=114.82ms
  k6m-ss-users-20261210-224315-1-pppxg http_req_failed................: 0.00% 0 out of 14672
  k6m-ss-users-20261210-224315-2-6bs5p http_req_failed................: 0.00% 0 out of 14709
  k6m-ss-users-20261210-224315-3-8lggr http_req_failed................: 0.00% 0 out of 14731
  k6m-ss-users-20261210-224315-4-zv9c8 http_req_failed................: 0.00% 0 out of 14705
  k6m-ss-users-20261210-224315-0-d7vzx http_req_failed................: 0.00% 0 out of 14706
```

## Attack (k6)
```
  k6-ss-attack-flood-20261210-224417-xzw7g http_req_duration..............: avg=1.17ms p(50)=1.14ms p(90)=1.3ms p(95)=1.36ms p(99)=1.52ms max=13.66ms
  k6-ss-attack-flood-20261210-224417-xzw7g http_req_failed................: 99.98% 167974 out of 167997
```
