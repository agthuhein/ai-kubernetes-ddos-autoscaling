# SeatSurge Exp 5a - LUCID (adapted model, re-check after 60s block) blocks, concentrated flood (keep-alive)

```
experiment: SeatSurge Exp 5a - LUCID (adapted model, re-check after 60s block) blocks, concentrated flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v2 (model 10t-10n-adapted-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=60 RECHECK=true TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.244.4.0/24   legit range 10.244.3.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 1 pod x 800 req/s = 800 req/s (RATE=800 RAMP=180 DURATION=300, starts 60s after legit)
started: Thu  3 Dec 2026 20:40:45 CET
```

## Scaling (event-service)
```
max_replicas=4
time_to_max_s=230   (from legit start)
time_to_max_after_attack_s=169
pod_minutes=27.9
extra_pod_minutes=15.9   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  61s  attack start (1 pod x 800 req/s - keep-alive)
+ 376s  attack finished
+ 726s  legit traffic finished
+ 737s  run end
```

## Legit users DURING the attack (315 s window)
```
requests=31465.1   failed=724.3
worst P95=10010.5 ms   worst P99=10010.9 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           91852.6 of 157814.9  (58.2 %)
legit requests blocked (403, mistakes):  27664.9 of 73025.5  (37.9 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 160148.6, answered 200: 65415.4
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 79 (10 s each)   model per window: median 21 ms, max 3795 ms
delay after the end of a window until LUCID decided: median 1.6 s, max 35.4 s   <- detector fell behind real time
attack connections (samples) flagged: 9,815 of 13,009 (75.4%)
legit connections (samples) flagged:  10,337 of 18,338 (56.4%)
attacker IPs ever on the block list:  1 of 1   first listed -4 s after attack start (window start)
legit IPs ever on the block list:     5 of 10   (10.244.3.59, 10.244.3.60, 10.244.3.61, 10.244.3.62, 10.244.3.63)
attack windows with an attacker IP on the list: 25 of 31
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  72894 requests, 27997 failed (38.41%)
Prometheus (approximate):       73008.8 requests, 27979.1 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261203-204223-4-cqzdv http_req_duration..............: avg=146.47ms p(50)=1.66ms p(90)=19.94ms p(95)=284.31ms p(99)=5.26s max=10s 
  k6m-ss-users-20261203-204223-0-jqgpq http_req_duration..............: avg=138.84ms p(50)=1.39ms p(90)=14.42ms p(95)=187.89ms p(99)=5.28s max=10s 
  k6m-ss-users-20261203-204223-1-hkxtv http_req_duration..............: avg=150.03ms p(50)=1.59ms p(90)=20.68ms p(95)=293.38ms p(99)=5.21s max=10s 
  k6m-ss-users-20261203-204223-2-nfqdf http_req_duration..............: avg=144.3ms p(50)=1.68ms p(90)=20.88ms p(95)=247.13ms p(99)=5.26s max=10s 
  k6m-ss-users-20261203-204223-3-tl6z6 http_req_duration..............: avg=151ms p(50)=1.56ms p(90)=20.32ms p(95)=299.97ms p(99)=5.28s max=10.01s
  k6m-ss-users-20261203-204223-4-cqzdv http_req_failed................: 37.57% 5478 out of 14578
  k6m-ss-users-20261203-204223-0-jqgpq http_req_failed................: 41.65% 6066 out of 14561
  k6m-ss-users-20261203-204223-1-hkxtv http_req_failed................: 37.59% 5487 out of 14594
  k6m-ss-users-20261203-204223-2-nfqdf http_req_failed................: 37.51% 5472 out of 14587
  k6m-ss-users-20261203-204223-3-tl6z6 http_req_failed................: 37.69% 5494 out of 14574
```

## Attack (k6)
```
  k6-ss-attack-flood-20261203-204324-jxknp http_req_duration..............: avg=361.34ms p(50)=742.81µs p(90)=405.45ms p(95)=3.21s p(99)=7.02s max=10.2s
  k6-ss-attack-flood-20261203-204324-jxknp http_req_failed................: 59.28% 93537 out of 157764
  k6-ss-attack-flood-20261203-204324-jxknp dropped_iterations.............: 10233 33.82542/s
```
