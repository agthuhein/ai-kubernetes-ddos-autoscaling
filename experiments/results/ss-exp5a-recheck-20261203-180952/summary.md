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
started: Thu  3 Dec 2026 18:09:52 CET
```

## Scaling (event-service)
```
max_replicas=5
time_to_max_s=261   (from legit start)
time_to_max_after_attack_s=201
pod_minutes=32.7
extra_pod_minutes=20.5   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  60s  attack start (1 pod x 800 req/s - keep-alive)
+ 373s  attack finished
+ 733s  legit traffic finished
+ 743s  run end
```

## Legit users DURING the attack (313 s window)
```
requests=31916.8   failed=0.0
worst P95=211.1 ms   worst P99=2002.5 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           57709.9 of 168822.9  (34.2 %)
legit requests blocked (403, mistakes):  0.0 of 74129.9  (0.0 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 170527.4, answered 200: 111979.5
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 80 (10 s each)   model per window: median 10 ms, max 176 ms
delay after the end of a window until LUCID decided: median 1.7 s, max 12.9 s   <- detector fell behind real time
attack connections (samples) flagged: 3,406 of 6,330 (53.8%)
legit connections (samples) flagged:  294 of 7,984 (3.7%)
attacker IPs ever on the block list:  1 of 1   first listed -4 s after attack start (window start)
legit IPs ever on the block list:     0 of 10
attack windows with an attacker IP on the list: 13 of 31
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73593 requests, 201 failed (0.27%)
Prometheus (approximate):       73477.1 requests, 99.5 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261203-181130-4-c8gzp http_req_duration..............: avg=23.53ms p(50)=2.91ms p(90)=8.31ms p(95)=20.76ms p(99)=339.1ms max=2.01s
  k6m-ss-users-20261203-181130-0-bp69h http_req_duration..............: avg=22.18ms p(50)=3.13ms p(90)=8.8ms p(95)=20.18ms p(99)=272.08ms max=2.01s
  k6m-ss-users-20261203-181130-1-6dr6b http_req_duration..............: avg=21.3ms p(50)=3.08ms p(90)=8.11ms p(95)=21.43ms p(99)=246.07ms max=2.01s
  k6m-ss-users-20261203-181130-2-jwg4v http_req_duration..............: avg=21.88ms p(50)=3.06ms p(90)=8.51ms p(95)=19.41ms p(99)=269.53ms max=2s
  k6m-ss-users-20261203-181130-3-pdjvx http_req_duration..............: avg=21.45ms p(50)=2.97ms p(90)=7.77ms p(95)=21.46ms p(99)=260.77ms max=2.01s
  k6m-ss-users-20261203-181130-4-c8gzp http_req_failed................: 0.29% 44 out of 14726
  k6m-ss-users-20261203-181130-0-bp69h http_req_failed................: 0.25% 38 out of 14718
  k6m-ss-users-20261203-181130-1-6dr6b http_req_failed................: 0.25% 38 out of 14694
  k6m-ss-users-20261203-181130-2-jwg4v http_req_failed................: 0.26% 39 out of 14727
  k6m-ss-users-20261203-181130-3-pdjvx http_req_failed................: 0.28% 42 out of 14728
```

## Attack (k6)
```
  k6-ss-attack-flood-20261203-181230-h7bs8 http_req_duration..............: avg=16.43ms p(50)=2.7ms p(90)=31.59ms p(95)=80.47ms p(99)=269.27ms max=1.89s
  k6-ss-attack-flood-20261203-181230-h7bs8 http_req_failed................: 34.18% 57403 out of 167925
  k6-ss-attack-flood-20261203-181230-h7bs8 dropped_iterations.............: 72 0.239991/s
```
