# SeatSurge Exp 5b - LUCID (adapted model, re-check after 60s block) blocks, distributed flood (keep-alive)

```
experiment: SeatSurge Exp 5b - LUCID (adapted model, re-check after 60s block) blocks, distributed flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v2 (model 10t-10n-adapted-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=60 RECHECK=true TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.244.4.0/24   legit range 10.244.3.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 32 pods x 25 req/s = 800 req/s (RATE=25 RAMP=180 DURATION=300, starts 60s after legit)
started: Thu  3 Dec 2026 17:13:35 CET
```

## Scaling (event-service)
```
max_replicas=3
time_to_max_s=194   (from legit start)
time_to_max_after_attack_s=133
pod_minutes=22.5
extra_pod_minutes=10.5   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  61s  attack start (32 pods x 25 req/s - keep-alive)
+ 402s  attack finished
+ 724s  legit traffic finished
+ 734s  run end
```

## Legit users DURING the attack (341 s window)
```
requests=34806.0   failed=0.0
worst P95=141.9 ms   worst P99=146.0 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           117584.4 of 168820.5  (69.7 %)
legit requests blocked (403, mistakes):  0.0 of 73967.5  (0.0 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 170587.4, answered 200: 52239.5
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 80 (10 s each)   model per window: median 10 ms, max 287 ms
delay after the end of a window until LUCID decided: median 1.6 s, max 8.0 s
attack connections (samples) flagged: 34,242 of 45,661 (75.0%)
legit connections (samples) flagged:  556 of 8,036 (6.9%)
attacker IPs ever on the block list:  32 of 32   first listed 5 s after attack start (window start)
legit IPs ever on the block list:     2 of 10   (10.244.3.4, 10.244.3.8)
attack windows with an attacker IP on the list: 33 of 34
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73565 requests, 159 failed (0.22%)
Prometheus (approximate):       73547.7 requests, 149.5 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261203-171524-0-ft8ww http_req_duration..............: avg=13.51ms p(50)=2.65ms p(90)=5.25ms p(95)=7.62ms p(99)=33.17ms max=2s
  k6m-ss-users-20261203-171524-1-dhd8q http_req_duration..............: avg=14.49ms p(50)=2.77ms p(90)=5.52ms p(95)=7.83ms p(99)=43.01ms max=2s
  k6m-ss-users-20261203-171524-2-r2bx6 http_req_duration..............: avg=13.76ms p(50)=2.79ms p(90)=5.39ms p(95)=7.73ms p(99)=37.25ms max=2s 
  k6m-ss-users-20261203-171524-3-5zh5j http_req_duration..............: avg=14.44ms p(50)=2.8ms p(90)=5.82ms p(95)=8.43ms p(99)=38.04ms max=2s
  k6m-ss-users-20261203-171524-4-bftpx http_req_duration..............: avg=14.15ms p(50)=2.73ms p(90)=5.44ms p(95)=7.72ms p(99)=42.93ms max=2s
  k6m-ss-users-20261203-171524-0-ft8ww http_req_failed................: 0.20% 30 out of 14707
  k6m-ss-users-20261203-171524-1-dhd8q http_req_failed................: 0.21% 32 out of 14704
  k6m-ss-users-20261203-171524-2-r2bx6 http_req_failed................: 0.22% 33 out of 14740
  k6m-ss-users-20261203-171524-3-5zh5j http_req_failed................: 0.21% 32 out of 14718
  k6m-ss-users-20261203-171524-4-bftpx http_req_failed................: 0.21% 32 out of 14696
```

## Attack (k6)
```
32 attacker pods, k6 totals: 167993 requests, 117008 failed (69.65%)
(per-pod k6 summaries are in k6-attack.log)
```
