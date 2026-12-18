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
started: Thu 10 Dec 2026 23:29:01 CET
```

## Scaling (event-service)
```
max_replicas=5
time_to_max_s=262   (from legit start)
time_to_max_after_attack_s=200
pod_minutes=29.8
extra_pod_minutes=18.6   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  62s  attack start (32 pods x 25 req/s - keep-alive)
+ 384s  attack finished
+ 726s  legit traffic finished
+ 737s  run end
```

## Legit users DURING the attack (322 s window)
```
requests=32833.7   failed=656.6
worst P95=3560.0 ms   worst P99=3936.6 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           48650.7 of 161560.8  (30.1 %)
legit requests blocked (403, mistakes):  600.3 of 73616.5  (0.8 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 163995.4, answered 200: 114223.2
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 80 (10 s each)   model per window: median 44 ms, max 1067 ms
delay after the end of a window until LUCID decided: median 2.2 s, max 22.7 s   <- detector fell behind real time
attack connections (samples) flagged: 15,943 of 45,229 (35.2%)
legit connections (samples) flagged:  595 of 20,800 (2.9%)
attacker IPs ever on the block list:  32 of 32   first listed 6 s after attack start (window start)
legit IPs ever on the block list:     1 of 10   (10.28.2.43)
attack windows with an attacker IP on the list: 21 of 32
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73418 requests, 870 failed (1.18%)
Prometheus (approximate):       73381.4 requests, 838.7 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261210-233049-1-nlwck http_req_duration..............: avg=346.46ms p(50)=8.81ms p(90)=1.86s p(95)=2.81s p(99)=3.56s max=4.27s
  k6m-ss-users-20261210-233049-2-jkvht http_req_duration..............: avg=245.68ms p(50)=8.32ms p(90)=996.8ms p(95)=2s p(99)=3.47s max=4.27s
  k6m-ss-users-20261210-233049-3-brv7f http_req_duration..............: avg=347.5ms p(50)=8.61ms p(90)=1.9s p(95)=2.8s p(99)=3.58s max=4.87s
  k6m-ss-users-20261210-233049-4-7xg9k http_req_duration..............: avg=348.3ms p(50)=8.56ms p(90)=1.88s p(95)=2.77s p(99)=3.58s max=4.49s
  k6m-ss-users-20261210-233049-0-vcr6m http_req_duration..............: avg=347.68ms p(50)=9.07ms p(90)=1.86s p(95)=2.71s p(99)=3.58s max=4.73s
  k6m-ss-users-20261210-233049-1-nlwck http_req_failed................: 0.36% 54 out of 14691
  k6m-ss-users-20261210-233049-2-jkvht http_req_failed................: 4.45% 653 out of 14652
  k6m-ss-users-20261210-233049-3-brv7f http_req_failed................: 0.39% 58 out of 14710
  k6m-ss-users-20261210-233049-4-7xg9k http_req_failed................: 0.30% 45 out of 14686
  k6m-ss-users-20261210-233049-0-vcr6m http_req_failed................: 0.40% 60 out of 14679
```

## Attack (k6)
```
32 attacker pods, k6 totals: 161472 requests, 48666 failed (30.14%)
(per-pod k6 summaries are in k6-attack.log)
```
