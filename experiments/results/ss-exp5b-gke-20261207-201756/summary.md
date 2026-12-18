# SeatSurge Exp 5b - LUCID (adapted model), distributed flood (keep-alive)

```
experiment: SeatSurge Exp 5b - LUCID (adapted model), distributed flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v2 (model 10t-10n-adapted-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 RECHECK=false TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.24.3.0/24   legit range 10.24.2.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 32 pods x 25 req/s = 800 req/s (RATE=25 RAMP=180 DURATION=300, starts 60s after legit)
started: Mon  7 Dec 2026 20:17:58 CET
```

## Scaling (event-service)
```
max_replicas=4
time_to_max_s=249   (from legit start)
time_to_max_after_attack_s=187
pod_minutes=23.0
extra_pod_minutes=12.1   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  62s  attack start (32 pods x 25 req/s - keep-alive)
+ 388s  attack finished
+ 729s  legit traffic finished
+ 740s  run end
```

## Legit users DURING the attack (326 s window)
```
requests=33251.7   failed=0.0
worst P95=1258.6 ms   worst P99=5302.7 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           92073.9 of 168908.8  (54.5 %)
legit requests blocked (403, mistakes):  603.4 of 74071.8  (0.8 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 170415.3, answered 200: 77444.5
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 80 (10 s each)   model per window: median 16 ms, max 325 ms
delay after the end of a window until LUCID decided: median 2.1 s, max 13.0 s   <- detector fell behind real time
attack connections (samples) flagged: 11,817 of 45,291 (26.1%)
legit connections (samples) flagged:  1,654 of 8,250 (20.0%)
attacker IPs ever on the block list:  32 of 32   first listed 91 s after attack start (window start)
legit IPs ever on the block list:     1 of 10   (10.24.2.152)
attack windows with an attacker IP on the list: 24 of 32
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73572 requests, 756 failed (1.03%)
Prometheus (approximate):       73507.2 requests, 700.7 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261207-201943-0-wwztq http_req_duration..............: avg=38.05ms p(50)=7.41ms p(90)=10.06ms p(95)=11.88ms p(99)=2s max=2.03s
  k6m-ss-users-20261207-201943-1-mlzcr http_req_duration..............: avg=36.55ms p(50)=7.01ms p(90)=9.9ms p(95)=11.95ms p(99)=2s max=2.01s
  k6m-ss-users-20261207-201943-2-pzf69 http_req_duration..............: avg=36.81ms p(50)=6.97ms p(90)=9.84ms p(95)=11.9ms p(99)=2s max=2.09s
  k6m-ss-users-20261207-201943-3-n4lh5 http_req_duration..............: avg=35.95ms p(50)=7.47ms p(90)=10.17ms p(95)=11.47ms p(99)=2s max=2.01s
  k6m-ss-users-20261207-201943-4-f28ns http_req_duration..............: avg=36.31ms p(50)=7.09ms p(90)=9.84ms p(95)=11.82ms p(99)=2s max=2.05s
  k6m-ss-users-20261207-201943-0-wwztq http_req_failed................: 0.18% 27 out of 14688
  k6m-ss-users-20261207-201943-1-mlzcr http_req_failed................: 0.21% 31 out of 14746
  k6m-ss-users-20261207-201943-2-pzf69 http_req_failed................: 4.31% 635 out of 14732
  k6m-ss-users-20261207-201943-3-n4lh5 http_req_failed................: 0.23% 35 out of 14718
  k6m-ss-users-20261207-201943-4-f28ns http_req_failed................: 0.19% 28 out of 14688
```

## Attack (k6)
```
32 attacker pods, k6 totals: 167968 requests, 91561 failed (54.51%)
(per-pod k6 summaries are in k6-attack.log)
```
