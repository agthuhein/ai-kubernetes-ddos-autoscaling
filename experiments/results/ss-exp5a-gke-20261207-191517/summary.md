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
started: Mon  7 Dec 2026 19:15:18 CET
```

## Scaling (event-service)
```
max_replicas=5
time_to_max_s=294   (from legit start)
time_to_max_after_attack_s=232
pod_minutes=31.8
extra_pod_minutes=20.7   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  62s  attack start (1 pod x 800 req/s - keep-alive)
+ 375s  attack finished
+ 735s  legit traffic finished
+ 746s  run end
```

## Legit users DURING the attack (313 s window)
```
requests=32049.4   failed=3235.3
worst P95=8508.4 ms   worst P99=8535.4 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           32221.3 of 158214.8  (20.4 %)
legit requests blocked (403, mistakes):  3010.3 of 74056.7  (4.1 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 159997.0, answered 200: 126719.5
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 81 (10 s each)   model per window: median 36 ms, max 841 ms
delay after the end of a window until LUCID decided: median 2.2 s, max 19.9 s   <- detector fell behind real time
attack connections (samples) flagged: 5,586 of 29,015 (19.3%)
legit connections (samples) flagged:  3,983 of 17,186 (23.2%)
attacker IPs ever on the block list:  1 of 1   first listed 20 s after attack start (window start)
legit IPs ever on the block list:     5 of 10   (10.24.2.109, 10.24.2.110, 10.24.2.111, 10.24.2.112, 10.24.2.113)
attack windows with an attacker IP on the list: 8 of 30
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73475 requests, 3271 failed (4.45%)
Prometheus (approximate):       73578.1 requests, 3382.7 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261207-191704-0-2m9c9 http_req_duration..............: avg=455.33ms p(50)=7.9ms p(90)=2s p(95)=3.45s p(99)=6.5s max=8.54s
  k6m-ss-users-20261207-191704-1-kwpj7 http_req_duration..............: avg=455.43ms p(50)=8.07ms p(90)=2s p(95)=3.29s p(99)=6.45s max=8.38s
  k6m-ss-users-20261207-191704-2-rbn6p http_req_duration..............: avg=454.05ms p(50)=8.14ms p(90)=2s p(95)=3.46s p(99)=6.46s max=8.67s
  k6m-ss-users-20261207-191704-3-5bpdv http_req_duration..............: avg=445.17ms p(50)=8.37ms p(90)=1.95s p(95)=3.2s p(99)=6.46s max=8.53s
  k6m-ss-users-20261207-191704-4-g2vxr http_req_duration..............: avg=447.54ms p(50)=8.33ms p(90)=1.96s p(95)=3.21s p(99)=6.48s max=8.4s
  k6m-ss-users-20261207-191704-0-2m9c9 http_req_failed................: 4.38% 645 out of 14700
  k6m-ss-users-20261207-191704-1-kwpj7 http_req_failed................: 4.48% 659 out of 14702
  k6m-ss-users-20261207-191704-2-rbn6p http_req_failed................: 4.47% 657 out of 14666
  k6m-ss-users-20261207-191704-3-5bpdv http_req_failed................: 4.43% 653 out of 14711
  k6m-ss-users-20261207-191704-4-g2vxr http_req_failed................: 4.47% 657 out of 14696
```

## Attack (k6)
```
  k6-ss-attack-flood-20261207-191806-9mzbv http_req_duration..............: avg=1.26s p(50)=21.37ms p(90)=5.81s p(95)=6.28s p(99)=7.01s max=8.76s
  k6-ss-attack-flood-20261207-191806-9mzbv http_req_failed................: 20.44% 32233 out of 157673
  k6-ss-attack-flood-20261207-191806-9mzbv dropped_iterations.............: 10322 33.994829/s
```
