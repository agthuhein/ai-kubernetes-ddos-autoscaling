# SeatSurge Exp 5b - LUCID (adapted model) blocks, distributed flood (keep-alive)

```
experiment: SeatSurge Exp 5b - LUCID (adapted model) blocks, distributed flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v2 (model 10t-10n-adapted-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.244.2.0/24   legit range 10.244.1.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 32 pods x 25 req/s = 800 req/s (RATE=25 RAMP=180 DURATION=300, starts 60s after legit)
started: Thu  3 Dec 2026 00:38:17 CET
```

## Scaling (event-service)
```
max_replicas=3
time_to_max_s=174   (from legit start)
time_to_max_after_attack_s=114
pod_minutes=17.9
extra_pod_minutes=5.8   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  60s  attack start (32 pods x 25 req/s - keep-alive)
+ 372s  attack finished
+ 726s  legit traffic finished
+ 736s  run end
```

## Legit users DURING the attack (312 s window)
```
requests=31705.3   failed=0.0
worst P95=114.0 ms   worst P99=158.7 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           147649.9 of 168224.0  (87.8 %)
legit requests blocked (403, mistakes):  13602.9 of 73380.8  (18.5 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 170337.6, answered 200: 21330.3
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 79 (10 s each)   model per window: median 9 ms, max 195 ms
delay after the end of a window until LUCID decided: median 1.6 s, max 5.3 s
attack connections (samples) flagged: 35,211 of 45,660 (77.1%)
legit connections (samples) flagged:  1,863 of 8,328 (22.4%)
attacker IPs ever on the block list:  32 of 32   first listed 6 s after attack start (window start)
legit IPs ever on the block list:     2 of 10   (10.244.1.145, 10.244.1.147)
attack windows with an attacker IP on the list: 26 of 31
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73264 requests, 13676 failed (18.67%)
Prometheus (approximate):       73200.6 requests, 13617.2 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261203-003956-1-xtxdg http_req_duration..............: avg=9.54ms p(50)=2.81ms p(90)=5.24ms p(95)=7.3ms p(99)=19.62ms max=2s
  k6m-ss-users-20261203-003956-2-qfn6t http_req_duration..............: avg=9.19ms p(50)=1.11ms p(90)=5.28ms p(95)=7.51ms p(99)=21.16ms max=2.01s
  k6m-ss-users-20261203-003956-3-2t4sp http_req_duration..............: avg=10.95ms p(50)=3.07ms p(90)=5.69ms p(95)=7.93ms p(99)=24.93ms max=2s
  k6m-ss-users-20261203-003956-4-gd44g http_req_duration..............: avg=9.36ms p(50)=887.91µs p(90)=4.96ms p(95)=7.45ms p(99)=20.81ms max=2s
  k6m-ss-users-20261203-003956-0-x9n85 http_req_duration..............: avg=10.56ms p(50)=2.89ms p(90)=5.33ms p(95)=7.1ms p(99)=21.39ms max=2s
  k6m-ss-users-20261203-003956-1-xtxdg http_req_failed................: 0.09% 14 out of 14696
  k6m-ss-users-20261203-003956-2-qfn6t http_req_failed................: 46.77% 6813 out of 14564
  k6m-ss-users-20261203-003956-3-2t4sp http_req_failed................: 0.11% 17 out of 14716
  k6m-ss-users-20261203-003956-4-gd44g http_req_failed................: 46.71% 6813 out of 14585
  k6m-ss-users-20261203-003956-0-x9n85 http_req_failed................: 0.12% 19 out of 14703
```

## Attack (k6)
```
32 attacker pods, k6 totals: 167978 requests, 147434 failed (87.77%)
(per-pod k6 summaries are in k6-attack.log)
```
