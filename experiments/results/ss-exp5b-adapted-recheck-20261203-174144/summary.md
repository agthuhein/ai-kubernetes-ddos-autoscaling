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
started: Thu  3 Dec 2026 17:41:44 CET
```

## Scaling (event-service)
```
max_replicas=5
time_to_max_s=260   (from legit start)
time_to_max_after_attack_s=200
pod_minutes=31.2
extra_pod_minutes=19.2   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  60s  attack start (32 pods x 25 req/s - keep-alive)
+ 376s  attack finished
+ 730s  legit traffic finished
+ 740s  run end
```

## Legit users DURING the attack (316 s window)
```
requests=31958.7   failed=6199.9
worst P95=10000.7 ms   worst P99=10000.7 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           98012.9 of 163332.1  (60.0 %)
legit requests blocked (403, mistakes):  15650.4 of 73390.0  (21.3 %)
proxy could not reach the sidecar (polls): 1.0
k6 cross-check (attacker side): sent 165554.3, answered 200: 65166.5
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 80 (10 s each)   model per window: median 31 ms, max 1306 ms
delay after the end of a window until LUCID decided: median 1.6 s, max 33.8 s   <- detector fell behind real time
attack connections (samples) flagged: 26,422 of 45,687 (57.8%)
legit connections (samples) flagged:  7,813 of 20,162 (38.8%)
attacker IPs ever on the block list:  32 of 32   first listed 5 s after attack start (window start)
legit IPs ever on the block list:     5 of 10   (10.244.3.29, 10.244.3.30, 10.244.3.31, 10.244.3.32, 10.244.3.33)
attack windows with an attacker IP on the list: 24 of 31
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73199 requests, 15987 failed (21.84%)
Prometheus (approximate):       73236.5 requests, 16003.8 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261203-174323-1-lqjj6 http_req_duration..............: avg=109.74ms p(50)=1.44ms p(90)=16.23ms p(95)=186.51ms p(99)=3.51s max=9.51s
  k6m-ss-users-20261203-174323-2-th6rh http_req_duration..............: avg=115.95ms p(50)=3.15ms p(90)=21.02ms p(95)=216.6ms p(99)=3.66s max=9.15s
  k6m-ss-users-20261203-174323-3-cpvgq http_req_duration..............: avg=113.9ms p(50)=3.32ms p(90)=21.23ms p(95)=198.92ms p(99)=3.42s max=10s 
  k6m-ss-users-20261203-174323-4-wt29w http_req_duration..............: avg=113.41ms p(50)=3.22ms p(90)=18.92ms p(95)=208.3ms p(99)=3.43s max=9.47s
  k6m-ss-users-20261203-174323-0-b62hw http_req_duration..............: avg=105.76ms p(50)=1.6ms p(90)=17.33ms p(95)=176.07ms p(99)=3.41s max=9.27s
  k6m-ss-users-20261203-174323-1-lqjj6 http_req_failed................: 41.77% 6095 out of 14589
  k6m-ss-users-20261203-174323-2-th6rh http_req_failed................: 8.53% 1253 out of 14684
  k6m-ss-users-20261203-174323-3-cpvgq http_req_failed................: 8.61% 1264 out of 14671
  k6m-ss-users-20261203-174323-4-wt29w http_req_failed................: 8.73% 1282 out of 14674
  k6m-ss-users-20261203-174323-0-b62hw http_req_failed................: 41.78% 6093 out of 14581
```

## Attack (k6)
```
32 attacker pods, k6 totals: 162984 requests, 98997 failed (60.74%)
(per-pod k6 summaries are in k6-attack.log)
```
