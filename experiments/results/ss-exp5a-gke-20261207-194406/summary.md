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
started: Mon  7 Dec 2026 19:44:08 CET
```

## Scaling (event-service)
```
max_replicas=5
time_to_max_s=278   (from legit start)
time_to_max_after_attack_s=216
pod_minutes=32.3
extra_pod_minutes=21.3   (pods above 1)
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
requests=31670.6   failed=3468.2
worst P95=8022.0 ms   worst P99=8022.0 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           34964.2 of 165791.0  (21.1 %)
legit requests blocked (403, mistakes):  7489.3 of 73820.4  (10.1 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 167290.9, answered 200: 131313.9
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 82 (10 s each)   model per window: median 29 ms, max 857 ms
delay after the end of a window until LUCID decided: median 2.1 s, max 21.8 s   <- detector fell behind real time
attack connections (samples) flagged: 3,449 of 25,968 (13.3%)
legit connections (samples) flagged:  4,015 of 15,042 (26.7%)
attacker IPs ever on the block list:  1 of 1   first listed 19 s after attack start (window start)
legit IPs ever on the block list:     6 of 10   (10.24.2.124, 10.24.2.129, 10.24.2.130, 10.24.2.131, 10.24.2.132, 10.24.2.133)
attack windows with an attacker IP on the list: 9 of 30
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73325 requests, 7665 failed (10.45%)
Prometheus (approximate):       73303.3 requests, 7666.5 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261207-194554-2-7v94n http_req_duration..............: avg=277.45ms p(50)=8.21ms p(90)=544.98ms p(95)=2s p(99)=5.54s max=7.07s
  k6m-ss-users-20261207-194554-3-rx2sh http_req_duration..............: avg=253.33ms p(50)=6.73ms p(90)=283.17ms p(95)=2s p(99)=5.24s max=7.1s
  k6m-ss-users-20261207-194554-4-5lqzf http_req_duration..............: avg=267.39ms p(50)=7.94ms p(90)=426.26ms p(95)=2s p(99)=5.53s max=7.09s
  k6m-ss-users-20261207-194554-0-dqpps http_req_duration..............: avg=266.27ms p(50)=8.43ms p(90)=487.17ms p(95)=2s p(99)=5.55s max=6.98s
  k6m-ss-users-20261207-194554-1-9gbrh http_req_duration..............: avg=277.67ms p(50)=7.85ms p(90)=637.96ms p(95)=2s p(99)=5.44s max=8.02s
  k6m-ss-users-20261207-194554-2-7v94n http_req_failed................: 4.37% 642 out of 14660
  k6m-ss-users-20261207-194554-3-rx2sh http_req_failed................: 24.93% 3648 out of 14632
  k6m-ss-users-20261207-194554-4-5lqzf http_req_failed................: 9.98% 1462 out of 14635
  k6m-ss-users-20261207-194554-0-dqpps http_req_failed................: 8.45% 1243 out of 14706
  k6m-ss-users-20261207-194554-1-9gbrh http_req_failed................: 4.56% 670 out of 14692
```

## Attack (k6)
```
  k6-ss-attack-flood-20261207-194656-mdz4v http_req_duration..............: avg=803.39ms p(50)=31.2ms p(90)=2.94s p(95)=5.02s p(99)=6.2s max=8.05s
  k6-ss-attack-flood-20261207-194656-mdz4v http_req_failed................: 21.13% 34825 out of 164813
  k6-ss-attack-flood-20261207-194656-mdz4v dropped_iterations.............: 3183 10.504835/s
```
