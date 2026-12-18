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
started: Thu 10 Dec 2026 22:59:39 CET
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
+ 374s  attack finished
+ 735s  legit traffic finished
+ 746s  run end
```

## Legit users DURING the attack (312 s window)
```
requests=31812.7   failed=0.0
worst P95=116.2 ms   worst P99=168.6 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           168568.1 of 168831.4  (99.8 %)
legit requests blocked (403, mistakes):  0.0 of 74064.7  (0.0 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 169455.4, answered 200: 306.0
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 80 (10 s each)   model per window: median 14 ms, max 41 ms
delay after the end of a window until LUCID decided: median 2.1 s, max 4.0 s
attack connections (samples) flagged: 5,410 of 6,031 (89.7%)
legit connections (samples) flagged:  0 of 7,900 (0.0%)
attacker IPs ever on the block list:  1 of 1   first listed -3 s after attack start (window start)
legit IPs ever on the block list:     0 of 10
attack windows with an attacker IP on the list: 31 of 31
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73469 requests, 0 failed (0.00%)
Prometheus (approximate):       73464.3 requests, 0.0 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261210-230127-0-x9cdt http_req_duration..............: avg=7.5ms p(50)=8.47ms p(90)=10.76ms p(95)=11.37ms p(99)=12.54ms max=159.36ms
  k6m-ss-users-20261210-230127-1-7dfwm http_req_duration..............: avg=7.19ms p(50)=8.09ms p(90)=10.48ms p(95)=11.11ms p(99)=12.46ms max=128.96ms
  k6m-ss-users-20261210-230127-2-fvs5j http_req_duration..............: avg=7.19ms p(50)=8.13ms p(90)=10.34ms p(95)=10.94ms p(99)=12.24ms max=174.08ms
  k6m-ss-users-20261210-230127-3-s54dk http_req_duration..............: avg=7.3ms p(50)=8.19ms p(90)=10.57ms p(95)=11.25ms p(99)=12.61ms max=164.25ms
  k6m-ss-users-20261210-230127-4-47dc2 http_req_duration..............: avg=7.07ms p(50)=7.92ms p(90)=10.28ms p(95)=10.98ms p(99)=12.49ms max=187.85ms
  k6m-ss-users-20261210-230127-0-x9cdt http_req_failed................: 0.00% 0 out of 14707
  k6m-ss-users-20261210-230127-1-7dfwm http_req_failed................: 0.00% 0 out of 14696
  k6m-ss-users-20261210-230127-2-fvs5j http_req_failed................: 0.00% 0 out of 14683
  k6m-ss-users-20261210-230127-3-s54dk http_req_failed................: 0.00% 0 out of 14699
  k6m-ss-users-20261210-230127-4-47dc2 http_req_failed................: 0.00% 0 out of 14684
```

## Attack (k6)
```
  k6-ss-attack-flood-20261210-230229-kls5k http_req_duration..............: avg=1.2ms p(50)=1.17ms p(90)=1.33ms p(95)=1.38ms p(99)=1.54ms max=13.2ms
  k6-ss-attack-flood-20261210-230229-kls5k http_req_failed................: 99.84% 167729 out of 167991
```
