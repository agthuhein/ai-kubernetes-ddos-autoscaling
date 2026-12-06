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
started: Sun  6 Dec 2026 19:29:48 CET
```

## Scaling (event-service)
```
max_replicas=2
time_to_max_s=129   (from legit start)
time_to_max_after_attack_s=69
pod_minutes=16.9
extra_pod_minutes=5.2   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  60s  attack start (1 pod x 800 req/s - keep-alive)
+ 377s  attack finished
+ 732s  legit traffic finished
+ 742s  run end
```

## Legit users DURING the attack (317 s window)
```
requests=30728.8   failed=17400.5
worst P95=11684.6 ms   worst P99=12770.2 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           65478.3 of 103492.2  (63.3 %)
legit requests blocked (403, mistakes):  19814.4 of 72566.5  (27.3 %)
proxy could not reach the sidecar (polls): 20.0
k6 cross-check (attacker side): sent 104982.3, answered 200: 21715.3
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 80 (10 s each)   model per window: median 61 ms, max 17684 ms
delay after the end of a window until LUCID decided: median 2.2 s, max 91.8 s   <- detector fell behind real time
attack connections (samples) flagged: 24,911 of 42,794 (58.2%)
legit connections (samples) flagged:  21,603 of 53,445 (40.4%)
attacker IPs ever on the block list:  1 of 1   first listed -5 s after attack start (window start)
legit IPs ever on the block list:     5 of 10   (10.244.4.39, 10.244.4.40, 10.244.4.41, 10.244.4.42, 10.244.4.43)
attack windows with an attacker IP on the list: 25 of 31
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  72314 requests, 27247 failed (37.68%)
Prometheus (approximate):       72625.6 requests, 27483.4 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261206-193128-3-69rtj http_req_duration..............: avg=1.1s p(50)=3.9ms p(90)=5.4s p(95)=10s p(99)=10.15s max=12.38s
  k6m-ss-users-20261206-193128-4-4qsv7 http_req_duration..............: avg=1.12s p(50)=3.93ms p(90)=5.72s p(95)=10s p(99)=10.13s max=11.3s 
  k6m-ss-users-20261206-193128-0-b8wql http_req_duration..............: avg=1.1s p(50)=3.94ms p(90)=5.32s p(95)=10s p(99)=10.14s max=11.97s
  k6m-ss-users-20261206-193128-1-s4wxs http_req_duration..............: avg=1.12s p(50)=3.49ms p(90)=5.62s p(95)=10s p(99)=10.1s max=13.45s
  k6m-ss-users-20261206-193128-2-cm5ns http_req_duration..............: avg=1.11s p(50)=3.64ms p(90)=5.63s p(95)=10s p(99)=10.21s max=12.8s 
  k6m-ss-users-20261206-193128-3-69rtj http_req_failed................: 35.20% 5093 out of 14468
  k6m-ss-users-20261206-193128-4-4qsv7 http_req_failed................: 35.24% 5109 out of 14496
  k6m-ss-users-20261206-193128-0-b8wql http_req_failed................: 35.07% 5077 out of 14473
  k6m-ss-users-20261206-193128-1-s4wxs http_req_failed................: 43.52% 6278 out of 14423
  k6m-ss-users-20261206-193128-2-cm5ns http_req_failed................: 39.36% 5690 out of 14454
```

## Attack (k6)
```
  k6-ss-attack-flood-20261206-193228-4dnjr http_req_duration..............: avg=1.78s p(50)=2.59ms p(90)=9.99s p(95)=10.02s p(99)=11.17s max=16.77s
  k6-ss-attack-flood-20261206-193228-4dnjr http_req_failed................: 79.31% 81738 out of 103058
  k6-ss-attack-flood-20261206-193228-4dnjr dropped_iterations.............: 64939 209.942539/s
```
