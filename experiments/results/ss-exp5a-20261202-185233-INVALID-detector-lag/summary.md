# SeatSurge Exp 5a - LUCID (public model) blocks, concentrated flood (keep-alive)

```
experiment: SeatSurge Exp 5a - LUCID (public model) blocks, concentrated flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v1 (model 10t-10n-public-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535
truth (only for counting mistakes): attack range 10.244.2.0/24   legit range 10.244.1.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 1 pod x 800 req/s = 800 req/s (RATE=800 RAMP=180 DURATION=300, starts 60s after legit)
started: Wed  2 Dec 2026 18:52:33 CET
```

## Scaling (event-service)
```
max_replicas=5
time_to_max_s=307   (from legit start)
time_to_max_after_attack_s=247
pod_minutes=35.3
extra_pod_minutes=23.1   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  60s  attack start (1 pod x 800 req/s
+ 373s  attack finished
+ 740s  legit traffic finished
+ 750s  run end
```

## Legit users DURING the attack (313 s window)
```
requests=31872.9   failed=988.2
worst P95=5605.5 ms   worst P99=5826.6 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           0.0 of 165230.7  (0.0 %)
legit requests blocked (403, mistakes):  9490.7 of 73825.1  (12.9 %)
proxy could not reach the sidecar (polls): 11.0
k6 cross-check (attacker side): sent 165552.6, answered 200: 164864.1
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 65 (10 s each)   processing per window: median 73 ms, max 8825 ms
attack connections (samples) flagged: 650 of 6,403 (10.2%)
legit connections (samples) flagged:  30 of 3,612 (0.8%)
attacker IPs ever on the block list:  0 of 1
legit IPs ever on the block list:     5 of 10   (10.244.1.29, 10.244.1.30, 10.244.1.31, 10.244.1.32, 10.244.1.33)
attack windows with an attacker IP on the list: 0 of 52
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73335 requests, 9659 failed (13.17%)
Prometheus (approximate):       73472.8 requests, 9684.2 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261202-185412-0-lgl9n http_req_duration..............: avg=105.43ms p(50)=4.1ms p(90)=94.87ms p(95)=605.09ms p(99)=2.42s max=5.56s
  k6m-ss-users-20261202-185412-1-6kclj http_req_duration..............: avg=94.04ms p(50)=3.01ms p(90)=85.99ms p(95)=547.91ms p(99)=2.11s max=5.24s
  k6m-ss-users-20261202-185412-2-hhrzv http_req_duration..............: avg=98ms p(50)=3.06ms p(90)=98.75ms p(95)=540.79ms p(99)=2.36s max=5.88s
  k6m-ss-users-20261202-185412-3-8gwrp http_req_duration..............: avg=37.78ms p(50)=2.88ms p(90)=22.75ms p(95)=132.76ms p(99)=913.11ms max=3.61s
  k6m-ss-users-20261202-185412-4-dfngj http_req_duration..............: avg=103.72ms p(50)=3.2ms p(90)=118.51ms p(95)=618.69ms p(99)=2.27s max=5.22s
  k6m-ss-users-20261202-185412-0-lgl9n http_req_failed................: 0.47% 70 out of 14693
  k6m-ss-users-20261202-185412-1-6kclj http_req_failed................: 18.17% 2665 out of 14662
  k6m-ss-users-20261202-185412-2-hhrzv http_req_failed................: 16.23% 2381 out of 14668
  k6m-ss-users-20261202-185412-3-8gwrp http_req_failed................: 18.57% 2717 out of 14624
  k6m-ss-users-20261202-185412-4-dfngj http_req_failed................: 12.43% 1826 out of 14688
```

## Attack (k6)
```
  k6-ss-attack-flood-20261202-185512-vgg45 http_req_duration..............: avg=324.42ms p(50)=11.31ms p(90)=1.05s p(95)=1.92s p(99)=3.58s max=6s 
  k6-ss-attack-flood-20261202-185512-vgg45 http_req_failed................: 0.39% 655 out of 164157
  k6-ss-attack-flood-20261202-185512-vgg45 dropped_iterations.............: 3843 12.698535/s
```
