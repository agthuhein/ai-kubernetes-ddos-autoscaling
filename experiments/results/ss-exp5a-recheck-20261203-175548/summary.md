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
started: Thu  3 Dec 2026 17:55:48 CET
```

## Scaling (event-service)
```
max_replicas=5
time_to_max_s=260   (from legit start)
time_to_max_after_attack_s=200
pod_minutes=32.5
extra_pod_minutes=20.3   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  60s  attack start (1 pod x 800 req/s - keep-alive)
+ 371s  attack finished
+ 730s  legit traffic finished
+ 740s  run end
```

## Legit users DURING the attack (311 s window)
```
requests=31704.9   failed=0.0
worst P95=2003.2 ms   worst P99=4314.6 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           57939.0 of 168991.7  (34.3 %)
legit requests blocked (403, mistakes):  1207.1 of 73978.4  (1.6 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 170598.2, answered 200: 111850.9
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 79 (10 s each)   model per window: median 12 ms, max 89 ms
delay after the end of a window until LUCID decided: median 1.6 s, max 9.8 s
attack connections (samples) flagged: 2,882 of 6,032 (47.8%)
legit connections (samples) flagged:  490 of 8,008 (6.1%)
attacker IPs ever on the block list:  1 of 1   first listed -5 s after attack start (window start)
legit IPs ever on the block list:     1 of 10   (10.244.3.42)
attack windows with an attacker IP on the list: 12 of 31
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73480 requests, 1439 failed (1.96%)
Prometheus (approximate):       73402.8 requests, 1356.2 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261203-175727-0-4mlm5 http_req_duration..............: avg=22.97ms p(50)=2.85ms p(90)=6.52ms p(95)=11.91ms p(99)=167.66ms max=2.01s
  k6m-ss-users-20261203-175727-1-pgxsz http_req_duration..............: avg=20.8ms p(50)=2.95ms p(90)=6.85ms p(95)=11.67ms p(99)=117.46ms max=2.01s
  k6m-ss-users-20261203-175727-2-xtznb http_req_duration..............: avg=21.03ms p(50)=2.96ms p(90)=5.72ms p(95)=9.42ms p(99)=130.12ms max=2s
  k6m-ss-users-20261203-175727-3-qbjj8 http_req_duration..............: avg=22.22ms p(50)=2.87ms p(90)=6.57ms p(95)=11.29ms p(99)=162.94ms max=2.04s
  k6m-ss-users-20261203-175727-4-wwkm9 http_req_duration..............: avg=21.26ms p(50)=2.87ms p(90)=6.57ms p(95)=11.28ms p(99)=131.32ms max=2.03s
  k6m-ss-users-20261203-175727-0-4mlm5 http_req_failed................: 0.32% 48 out of 14716
  k6m-ss-users-20261203-175727-1-pgxsz http_req_failed................: 0.35% 52 out of 14700
  k6m-ss-users-20261203-175727-2-xtznb http_req_failed................: 0.28% 42 out of 14686
  k6m-ss-users-20261203-175727-3-qbjj8 http_req_failed................: 8.49% 1248 out of 14690
  k6m-ss-users-20261203-175727-4-wwkm9 http_req_failed................: 0.33% 49 out of 14688
```

## Attack (k6)
```
  k6-ss-attack-flood-20261203-175827-v98n4 http_req_duration..............: avg=6.44ms p(50)=2.11ms p(90)=10.87ms p(95)=25.34ms p(99)=99.66ms max=384.32ms
  k6-ss-attack-flood-20261203-175827-v98n4 http_req_failed................: 34.28% 57598 out of 167997
```
