# SeatSurge Exp 4a - LUCID (public model), concentrated flood (keep-alive)

```
experiment: SeatSurge Exp 4a - LUCID (public model), concentrated flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v1 (model 10t-10n-public-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 RECHECK=false TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.24.3.0/24   legit range 10.24.2.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 1 pod x 800 req/s = 800 req/s (RATE=800 RAMP=180 DURATION=300, starts 60s after legit)
started: Mon  7 Dec 2026 18:28:33 CET
```

## Scaling (event-service)
```
max_replicas=5
time_to_max_s=276   (from legit start)
time_to_max_after_attack_s=214
pod_minutes=33.5
extra_pod_minutes=22.5   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  62s  attack start (1 pod x 800 req/s - keep-alive)
+ 372s  attack finished
+ 730s  legit traffic finished
+ 741s  run end
```

## Legit users DURING the attack (310 s window)
```
requests=31604.4   failed=2.0
worst P95=5553.5 ms   worst P99=5553.5 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           0.0 of 167745.8  (0.0 %)
legit requests blocked (403, mistakes):  0.0 of 74182.7  (0.0 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 168081.6, answered 200: 168060.5
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 81 (10 s each)   model per window: median 36 ms, max 654 ms
delay after the end of a window until LUCID decided: median 2.2 s, max 19.2 s   <- detector fell behind real time
attack connections (samples) flagged: 1,087 of 22,072 (4.9%)
legit connections (samples) flagged:  464 of 11,762 (3.9%)
attacker IPs ever on the block list:  0 of 1
legit IPs ever on the block list:     0 of 10
attack windows with an attacker IP on the list: 0 of 31
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73582 requests, 248 failed (0.34%)
Prometheus (approximate):       73574.6 requests, 251.7 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261207-183026-2-rglpx http_req_duration..............: avg=195.71ms p(50)=6.9ms p(90)=376.23ms p(95)=2s p(99)=2.72s max=5.01s
  k6m-ss-users-20261207-183026-3-nsvkf http_req_duration..............: avg=186.4ms p(50)=6.67ms p(90)=206.15ms p(95)=2s p(99)=2.53s max=4.88s
  k6m-ss-users-20261207-183026-4-scm95 http_req_duration..............: avg=191.93ms p(50)=6.76ms p(90)=232.85ms p(95)=2s p(99)=2.78s max=4.83s
  k6m-ss-users-20261207-183026-0-sbgsm http_req_duration..............: avg=194.84ms p(50)=6.87ms p(90)=419.68ms p(95)=2s p(99)=2.61s max=4.91s
  k6m-ss-users-20261207-183026-1-f9dj7 http_req_duration..............: avg=190.9ms p(50)=6.62ms p(90)=192.92ms p(95)=2s p(99)=2.75s max=5.87s
  k6m-ss-users-20261207-183026-2-rglpx http_req_failed................: 0.38% 57 out of 14728
  k6m-ss-users-20261207-183026-3-nsvkf http_req_failed................: 0.26% 39 out of 14701
  k6m-ss-users-20261207-183026-4-scm95 http_req_failed................: 0.33% 50 out of 14716
  k6m-ss-users-20261207-183026-0-sbgsm http_req_failed................: 0.38% 56 out of 14714
  k6m-ss-users-20261207-183026-1-f9dj7 http_req_failed................: 0.31% 46 out of 14723
```

## Attack (k6)
```
  k6-ss-attack-flood-20261207-183128-lt2k5 http_req_duration..............: avg=322.31ms p(50)=8.16ms p(90)=1.36s p(95)=2.37s p(99)=3.6s max=5.89s
  k6-ss-attack-flood-20261207-183128-lt2k5 http_req_failed................: 0.01% 21 out of 166693
  k6-ss-attack-flood-20261207-183128-lt2k5 dropped_iterations.............: 1301 4.336551/s
```
