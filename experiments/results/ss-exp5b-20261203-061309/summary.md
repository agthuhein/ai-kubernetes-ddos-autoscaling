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
started: Thu  3 Dec 2026 06:13:09 CET
```

## Scaling (event-service)
```
max_replicas=3
time_to_max_s=174   (from legit start)
time_to_max_after_attack_s=114
pod_minutes=17.3
extra_pod_minutes=5.3   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  60s  attack start (32 pods x 25 req/s - keep-alive)
+ 371s  attack finished
+ 724s  legit traffic finished
+ 735s  run end
```

## Legit users DURING the attack (311 s window)
```
requests=31383.9   failed=13.7
worst P95=2002.9 ms   worst P99=2003.1 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           148556.1 of 168960.2  (87.9 %)
legit requests blocked (403, mistakes):  14409.4 of 73770.8  (19.5 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 170307.5, answered 200: 21044.0
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 80 (10 s each)   model per window: median 8 ms, max 217 ms
delay after the end of a window until LUCID decided: median 1.4 s, max 5.0 s
attack connections (samples) flagged: 35,254 of 45,632 (77.3%)
legit connections (samples) flagged:  1,699 of 7,937 (21.4%)
attacker IPs ever on the block list:  32 of 32   first listed 5 s after attack start (window start)
legit IPs ever on the block list:     2 of 10   (10.244.1.165, 10.244.1.168)
attack windows with an attacker IP on the list: 26 of 31
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73284 requests, 14464 failed (19.74%)
Prometheus (approximate):       73206.4 requests, 14388.8 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261203-061449-4-h9kv2 http_req_duration..............: avg=7.24ms p(50)=3.11ms p(90)=5.36ms p(95)=6.96ms p(99)=14.18ms max=2s 
  k6m-ss-users-20261203-061449-0-5jvsj http_req_duration..............: avg=6.44ms p(50)=2.82ms p(90)=4.68ms p(95)=5.76ms p(99)=12.19ms max=2s 
  k6m-ss-users-20261203-061449-1-brpls http_req_duration..............: avg=5.72ms p(50)=754.41µs p(90)=4.08ms p(95)=5.24ms p(99)=10.85ms max=2s 
  k6m-ss-users-20261203-061449-2-lw4wt http_req_duration..............: avg=6.6ms p(50)=2.79ms p(90)=4.98ms p(95)=6.44ms p(99)=13.02ms max=2s 
  k6m-ss-users-20261203-061449-3-24r62 http_req_duration..............: avg=5.99ms p(50)=816.45µs p(90)=4.43ms p(95)=5.78ms p(99)=13.39ms max=2s 
  k6m-ss-users-20261203-061449-4-h9kv2 http_req_failed................: 0.19% 28 out of 14716
  k6m-ss-users-20261203-061449-0-5jvsj http_req_failed................: 0.16% 25 out of 14714
  k6m-ss-users-20261203-061449-1-brpls http_req_failed................: 49.40% 7192 out of 14557
  k6m-ss-users-20261203-061449-2-lw4wt http_req_failed................: 0.17% 26 out of 14734
  k6m-ss-users-20261203-061449-3-24r62 http_req_failed................: 49.39% 7193 out of 14563
```

## Attack (k6)
```
32 attacker pods, k6 totals: 167982 requests, 147696 failed (87.92%)
(per-pod k6 summaries are in k6-attack.log)
```
