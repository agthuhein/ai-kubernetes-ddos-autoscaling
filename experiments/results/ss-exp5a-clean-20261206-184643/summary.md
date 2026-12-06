# SeatSurge Exp 5a - LUCID (clean model), concentrated flood (keep-alive)

```
experiment: SeatSurge Exp 5a - LUCID (clean model), concentrated flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v3 (model 10t-10n-clean-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 RECHECK=false TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.244.1.0/24   legit range 10.244.4.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 1 pod x 800 req/s = 800 req/s (RATE=800 RAMP=180 DURATION=300, starts 60s after legit)
started: Sun  6 Dec 2026 18:46:44 CET
```

## Scaling (event-service)
```
max_replicas=2
time_to_max_s=127   (from legit start)
time_to_max_after_attack_s=67
pod_minutes=14.4
extra_pod_minutes=2.4   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  60s  attack start (1 pod x 800 req/s - keep-alive)
+ 373s  attack finished
+ 724s  legit traffic finished
+ 734s  run end
```

## Legit users DURING the attack (313 s window)
```
requests=31951.4   failed=0.0
worst P95=121.9 ms   worst P99=170.0 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           156392.5 of 168203.0  (93.0 %)
legit requests blocked (403, mistakes):  0.0 of 73798.4  (0.0 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 170060.8, answered 200: 12329.7
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 79 (10 s each)   model per window: median 10 ms, max 70 ms
delay after the end of a window until LUCID decided: median 1.9 s, max 5.3 s
attack connections (samples) flagged: 4,799 of 6,033 (79.5%)
legit connections (samples) flagged:  267 of 7,900 (3.4%)
attacker IPs ever on the block list:  1 of 1   first listed -5 s after attack start (window start)
legit IPs ever on the block list:     0 of 10
attack windows with an attacker IP on the list: 27 of 31
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73596 requests, 0 failed (0.00%)
Prometheus (approximate):       73606.4 requests, 0.0 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261206-184823-4-tjkkl http_req_duration..............: avg=4.25ms p(50)=3.58ms p(90)=6ms p(95)=8.35ms p(99)=22.21ms max=354.86ms
  k6m-ss-users-20261206-184823-0-b46xb http_req_duration..............: avg=4.28ms p(50)=3.34ms p(90)=6.77ms p(95)=9.27ms p(99)=23.77ms max=487.79ms
  k6m-ss-users-20261206-184823-1-gkh86 http_req_duration..............: avg=4.54ms p(50)=3.62ms p(90)=6.76ms p(95)=9.73ms p(99)=24.87ms max=350.95ms
  k6m-ss-users-20261206-184823-2-tbnsm http_req_duration..............: avg=4.58ms p(50)=3.75ms p(90)=6.64ms p(95)=9.48ms p(99)=24.62ms max=358.91ms
  k6m-ss-users-20261206-184823-3-st8kj http_req_duration..............: avg=4.35ms p(50)=3.5ms p(90)=6.39ms p(95)=8.77ms p(99)=24.14ms max=374.52ms
  k6m-ss-users-20261206-184823-4-tjkkl http_req_failed................: 0.00% 0 out of 14719
  k6m-ss-users-20261206-184823-0-b46xb http_req_failed................: 0.00% 0 out of 14710
  k6m-ss-users-20261206-184823-1-gkh86 http_req_failed................: 0.00% 0 out of 14702
  k6m-ss-users-20261206-184823-2-tbnsm http_req_failed................: 0.00% 0 out of 14708
  k6m-ss-users-20261206-184823-3-st8kj http_req_failed................: 0.00% 0 out of 14757
```

## Attack (k6)
```
  k6-ss-attack-flood-20261206-184923-d9gdg http_req_duration..............: avg=774.14µs p(50)=182.91µs p(90)=939.3µs p(95)=3.28ms p(99)=9.49ms max=147.97ms
  k6-ss-attack-flood-20261206-184923-d9gdg http_req_failed................: 92.97% 156201 out of 167997
```
