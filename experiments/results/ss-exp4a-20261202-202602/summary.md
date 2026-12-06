# SeatSurge Exp 4a - LUCID (public model) blocks, concentrated flood (keep-alive)

```
experiment: SeatSurge Exp 4a - LUCID (public model) blocks, concentrated flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v1 (model 10t-10n-public-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.244.2.0/24   legit range 10.244.1.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 1 pod x 800 req/s = 800 req/s (RATE=800 RAMP=180 DURATION=300, starts 60s after legit)
started: Wed  2 Dec 2026 20:26:02 CET
```

## Scaling (event-service)
```
max_replicas=3
time_to_max_s=174   (from legit start)
time_to_max_after_attack_s=114
pod_minutes=21.8
extra_pod_minutes=9.7   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  60s  attack start (1 pod x 800 req/s - keep-alive)
+ 377s  attack finished
+ 730s  legit traffic finished
+ 741s  run end
```

## Legit users DURING the attack (317 s window)
```
requests=32132.6   failed=7057.5
worst P95=10040.8 ms   worst P99=10090.1 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           0.0 of 82773.7  (0.0 %)
legit requests blocked (403, mistakes):  0.0 of 73979.4  (0.0 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 82918.7, answered 200: 60343.2
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 80 (10 s each)   model per window: median 51 ms, max 6928 ms
delay after the end of a window until LUCID decided: median 2.1 s, max 38.9 s   <- detector fell behind real time
attack connections (samples) flagged: 3,343 of 53,097 (6.3%)
legit connections (samples) flagged:  4,175 of 41,788 (10.0%)
attacker IPs ever on the block list:  0 of 1
legit IPs ever on the block list:     0 of 10
attack windows with an attacker IP on the list: 0 of 31
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73428 requests, 7142 failed (9.73%)
Prometheus (approximate):       73449.1 requests, 7218.9 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261202-202742-0-bhcv6 http_req_duration..............: avg=1.24s p(50)=4.73ms p(90)=8.77s p(95)=10s p(99)=10s max=10.16s
  k6m-ss-users-20261202-202742-1-rhjpl http_req_duration..............: avg=1.3s p(50)=5.37ms p(90)=9.54s p(95)=10s p(99)=10s max=10.17s
  k6m-ss-users-20261202-202742-2-lmcxp http_req_duration..............: avg=1.26s p(50)=5.06ms p(90)=8.97s p(95)=10s p(99)=10s max=10.15s
  k6m-ss-users-20261202-202742-3-27gxs http_req_duration..............: avg=1.28s p(50)=5.28ms p(90)=9.3s p(95)=10s p(99)=10s max=10.17s
  k6m-ss-users-20261202-202742-4-lmltt http_req_duration..............: avg=1.24s p(50)=5.06ms p(90)=8.74s p(95)=10s p(99)=10s max=10.11s
  k6m-ss-users-20261202-202742-0-bhcv6 http_req_failed................: 9.47% 1391 out of 14684
  k6m-ss-users-20261202-202742-1-rhjpl http_req_failed................: 10.00% 1472 out of 14711
  k6m-ss-users-20261202-202742-2-lmcxp http_req_failed................: 9.61% 1411 out of 14671
  k6m-ss-users-20261202-202742-3-27gxs http_req_failed................: 9.83% 1442 out of 14657
  k6m-ss-users-20261202-202742-4-lmltt http_req_failed................: 9.69% 1426 out of 14705
```

## Attack (k6)
```
  k6-ss-attack-flood-20261202-202842-trkn6 http_req_duration..............: avg=3.58s p(50)=188.04ms p(90)=10s p(95)=10s p(99)=10.02s max=10.21s
  k6-ss-attack-flood-20261202-202842-trkn6 http_req_failed................: 27.27% 22444 out of 82297
  k6-ss-attack-flood-20261202-202842-trkn6 dropped_iterations.............: 85700 279.313712/s
```
