# SeatSurge Exp 5b - LUCID (clean model), distributed flood (keep-alive)

```
experiment: SeatSurge Exp 5b - LUCID (clean model), distributed flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v3 (model 10t-10n-clean-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 RECHECK=false TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.244.1.0/24   legit range 10.244.4.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 32 pods x 25 req/s = 800 req/s (RATE=25 RAMP=180 DURATION=300, starts 60s after legit)
started: Sun  6 Dec 2026 20:13:43 CET
```

## Scaling (event-service)
```
max_replicas=4
time_to_max_s=231   (from legit start)
time_to_max_after_attack_s=170
pod_minutes=23.5
extra_pod_minutes=11.4   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  61s  attack start (32 pods x 25 req/s - keep-alive)
+ 399s  attack finished
+ 735s  legit traffic finished
+ 745s  run end
```

## Legit users DURING the attack (338 s window)
```
requests=32978.4   failed=19377.2
worst P95=10414.3 ms   worst P99=10832.5 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           21722.1 of 93712.7  (23.2 %)
legit requests blocked (403, mistakes):  23934.4 of 72806.0  (32.9 %)
proxy could not reach the sidecar (polls): 36.0
k6 cross-check (attacker side): sent 94230.6, answered 200: 21735.3
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 79 (10 s each)   model per window: median 71 ms, max 46425 ms
delay after the end of a window until LUCID decided: median 2.0 s, max 105.7 s   <- detector fell behind real time
attack connections (samples) flagged: 27,209 of 63,863 (42.6%)
legit connections (samples) flagged:  21,691 of 59,370 (36.5%)
attacker IPs ever on the block list:  32 of 32   first listed 5 s after attack start (window start)
legit IPs ever on the block list:     10 of 10   (10.244.4.64, 10.244.4.65, 10.244.4.66, 10.244.4.67, 10.244.4.68, 10.244.4.69, 10.244.4.70, 10.244.4.71, 10.244.4.72, 10.244.4.73)
attack windows with an attacker IP on the list: 21 of 33
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  72407 requests, 35364 failed (48.84%)
Prometheus (approximate):       72270.3 requests, 35191.1 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261206-201522-0-dnwzw http_req_duration..............: avg=1.46s p(50)=3.54ms p(90)=9.99s p(95)=10s p(99)=10.06s max=10.49s
  k6m-ss-users-20261206-201522-1-fd4wf http_req_duration..............: avg=1.45s p(50)=3.38ms p(90)=9.99s p(95)=10s p(99)=10.09s max=10.65s
  k6m-ss-users-20261206-201522-2-dhqjr http_req_duration..............: avg=1.44s p(50)=3.59ms p(90)=9.99s p(95)=10s p(99)=10.06s max=10.69s
  k6m-ss-users-20261206-201522-3-7ps6x http_req_duration..............: avg=1.44s p(50)=3.77ms p(90)=9.99s p(95)=10s p(99)=10.07s max=11.04s
  k6m-ss-users-20261206-201522-4-92jkg http_req_duration..............: avg=1.45s p(50)=3.66ms p(90)=9.99s p(95)=10s p(99)=10.04s max=10.78s
  k6m-ss-users-20261206-201522-0-dnwzw http_req_failed................: 51.53% 7457 out of 14470
  k6m-ss-users-20261206-201522-1-fd4wf http_req_failed................: 49.95% 7226 out of 14464
  k6m-ss-users-20261206-201522-2-dhqjr http_req_failed................: 47.14% 6835 out of 14498
  k6m-ss-users-20261206-201522-3-7ps6x http_req_failed................: 49.83% 7209 out of 14467
  k6m-ss-users-20261206-201522-4-92jkg http_req_failed................: 45.74% 6637 out of 14508
```

## Attack (k6)
```
32 attacker pods, k6 totals: 93432 requests, 72214 failed (77.29%)
(per-pod k6 summaries are in k6-attack.log)
```
