# SeatSurge Exp 5a - LUCID (adapted model), concentrated flood (keep-alive)

```
experiment: SeatSurge Exp 5a - LUCID (adapted model), concentrated flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v2 (model 10t-10n-adapted-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 RECHECK=false TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.24.3.0/24   legit range 10.24.2.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 1 pod x 800 req/s = 800 req/s (RATE=800 RAMP=180 DURATION=300, starts 60s after legit)
started: Mon  7 Dec 2026 19:29:44 CET
```

## Scaling (event-service)
```
max_replicas=5
time_to_max_s=277   (from legit start)
time_to_max_after_attack_s=215
pod_minutes=32.4
extra_pod_minutes=21.4   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  62s  attack start (1 pod x 800 req/s - keep-alive)
+ 374s  attack finished
+ 734s  legit traffic finished
+ 745s  run end
```

## Legit users DURING the attack (312 s window)
```
requests=31844.2   failed=3667.9
worst P95=8246.4 ms   worst P99=8460.1 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           35106.0 of 163683.9  (21.4 %)
legit requests blocked (403, mistakes):  7354.0 of 73928.8  (9.9 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 165438.4, answered 200: 129262.2
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 80 (10 s each)   model per window: median 38 ms, max 1265 ms
delay after the end of a window until LUCID decided: median 2.2 s, max 21.7 s   <- detector fell behind real time
attack connections (samples) flagged: 4,762 of 29,642 (16.1%)
legit connections (samples) flagged:  4,219 of 17,891 (23.6%)
attacker IPs ever on the block list:  1 of 1   first listed 20 s after attack start (window start)
legit IPs ever on the block list:     5 of 10   (10.24.2.119, 10.24.2.120, 10.24.2.121, 10.24.2.122, 10.24.2.123)
attack windows with an attacker IP on the list: 9 of 30
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73451 requests, 7593 failed (10.34%)
Prometheus (approximate):       73485.9 requests, 7645.0 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261207-193129-3-94gfn http_req_duration..............: avg=420.29ms p(50)=7.91ms p(90)=2s p(95)=2.87s p(99)=5.91s max=7.91s
  k6m-ss-users-20261207-193129-4-4xjs2 http_req_duration..............: avg=365.12ms p(50)=6.23ms p(90)=981.11ms p(95)=2.86s p(99)=5.99s max=7.7s 
  k6m-ss-users-20261207-193129-0-rc65g http_req_duration..............: avg=436.72ms p(50)=7.68ms p(90)=2s p(95)=2.86s p(99)=5.92s max=8.07s
  k6m-ss-users-20261207-193129-1-wz7qm http_req_duration..............: avg=421.6ms p(50)=8.05ms p(90)=2s p(95)=2.97s p(99)=5.91s max=8.51s
  k6m-ss-users-20261207-193129-2-nz824 http_req_duration..............: avg=422.91ms p(50)=8.14ms p(90)=2s p(95)=2.82s p(99)=5.95s max=7.81s
  k6m-ss-users-20261207-193129-3-94gfn http_req_failed................: 5.67% 834 out of 14684
  k6m-ss-users-20261207-193129-4-4xjs2 http_req_failed................: 26.18% 3840 out of 14666
  k6m-ss-users-20261207-193129-0-rc65g http_req_failed................: 8.53% 1254 out of 14689
  k6m-ss-users-20261207-193129-1-wz7qm http_req_failed................: 5.65% 832 out of 14708
  k6m-ss-users-20261207-193129-2-nz824 http_req_failed................: 5.66% 833 out of 14704
```

## Attack (k6)
```
  k6-ss-attack-flood-20261207-193231-fw5j4 http_req_duration..............: avg=1.1s p(50)=37.39ms p(90)=4.88s p(95)=5.72s p(99)=6.55s max=8.62s
  k6-ss-attack-flood-20261207-193231-fw5j4 http_req_failed................: 21.49% 35037 out of 162994
  k6-ss-attack-flood-20261207-193231-fw5j4 dropped_iterations.............: 5002 16.500744/s
```
