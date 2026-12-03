# SeatSurge Exp 5b - LUCID (public model) blocks, distributed flood (keep-alive)

```
experiment: SeatSurge Exp 5b - LUCID (public model) blocks, distributed flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v1 (model 10t-10n-public-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.244.2.0/24   legit range 10.244.1.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 32 pods x 25 req/s = 800 req/s (RATE=25 RAMP=180 DURATION=300, starts 60s after legit)
started: Wed  2 Dec 2026 21:13:28 CET
```

## Scaling (event-service)
```
max_replicas=4
time_to_max_s=215   (from legit start)
time_to_max_after_attack_s=155
pod_minutes=26.1
extra_pod_minutes=14.1   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  60s  attack start (32 pods x 25 req/s - keep-alive)
+ 384s  attack finished
+ 730s  legit traffic finished
+ 740s  run end
```

## Legit users DURING the attack (324 s window)
```
requests=32531.6   failed=3974.7
worst P95=10185.5 ms   worst P99=10867.1 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           2825.3 of 102536.7  (2.8 %)
legit requests blocked (403, mistakes):  0.0 of 73423.9  (0.0 %)
proxy could not reach the sidecar (polls): 6.0
k6 cross-check (attacker side): sent 103315.0, answered 200: 86213.8
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 80 (10 s each)   model per window: median 43 ms, max 15858 ms
delay after the end of a window until LUCID decided: median 1.9 s, max 65.5 s   <- detector fell behind real time
attack connections (samples) flagged: 4,209 of 58,071 (7.2%)
legit connections (samples) flagged:  4,008 of 36,397 (11.0%)
attacker IPs ever on the block list:  11 of 32   first listed 36 s after attack start (window start)
legit IPs ever on the block list:     0 of 10
attack windows with an attacker IP on the list: 3 of 32
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73131 requests, 3918 failed (5.36%)
Prometheus (approximate):       73130.7 requests, 3973.1 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261202-211507-0-frd7s http_req_duration..............: avg=914.19ms p(50)=4.01ms p(90)=3.11s p(95)=8.78s p(99)=10s max=10.42s
  k6m-ss-users-20261202-211507-1-xm885 http_req_duration..............: avg=918.94ms p(50)=4.48ms p(90)=3.23s p(95)=8.52s p(99)=10s max=11.09s
  k6m-ss-users-20261202-211507-2-h7g6q http_req_duration..............: avg=918.15ms p(50)=4.35ms p(90)=3.18s p(95)=8.72s p(99)=10s max=10.31s
  k6m-ss-users-20261202-211507-3-464cd http_req_duration..............: avg=922.75ms p(50)=4.59ms p(90)=3.22s p(95)=8.74s p(99)=10s max=10.43s
  k6m-ss-users-20261202-211507-4-nrm49 http_req_duration..............: avg=911.71ms p(50)=4.69ms p(90)=3.14s p(95)=8.49s p(99)=10s max=10.16s
  k6m-ss-users-20261202-211507-0-frd7s http_req_failed................: 5.34% 782 out of 14623
  k6m-ss-users-20261202-211507-1-xm885 http_req_failed................: 5.20% 761 out of 14624
  k6m-ss-users-20261202-211507-2-h7g6q http_req_failed................: 5.40% 791 out of 14630
  k6m-ss-users-20261202-211507-3-464cd http_req_failed................: 5.46% 801 out of 14654
  k6m-ss-users-20261202-211507-4-nrm49 http_req_failed................: 5.36% 783 out of 14600
```

## Attack (k6)
```
32 attacker pods, k6 totals: 102235 requests, 16753 failed (16.39%)
(per-pod k6 summaries are in k6-attack.log)
```
