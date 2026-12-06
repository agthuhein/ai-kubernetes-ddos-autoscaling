# SeatSurge Exp 5a - LUCID (adapted model) blocks, concentrated flood (keep-alive)

```
experiment: SeatSurge Exp 5a - LUCID (adapted model) blocks, concentrated flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v2 (model 10t-10n-adapted-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.244.2.0/24   legit range 10.244.1.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 1 pod x 800 req/s = 800 req/s (RATE=800 RAMP=180 DURATION=300, starts 60s after legit)
started: Wed  2 Dec 2026 23:56:07 CET
```

## Scaling (event-service)
```
max_replicas=1
time_to_max_s=n/a   (never scaled)
pod_minutes=12.2
extra_pod_minutes=0.0   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  61s  attack start (1 pod x 800 req/s - keep-alive)
+ 370s  attack finished
+ 730s  legit traffic finished
+ 741s  run end
```

## Legit users DURING the attack (309 s window)
```
requests=31517.9   failed=0.0
worst P95=445.0 ms   worst P99=1112.1 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           168424.1 of 168497.3  (100.0 %)
legit requests blocked (403, mistakes):  0.0 of 73876.2  (0.0 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 169385.9, answered 200: 38.0
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 80 (10 s each)   model per window: median 10 ms, max 52 ms
delay after the end of a window until LUCID decided: median 1.6 s, max 3.1 s
attack connections (samples) flagged: 5,839 of 6,039 (96.7%)
legit connections (samples) flagged:  522 of 7,975 (6.5%)
attacker IPs ever on the block list:  1 of 1   first listed -5 s after attack start (window start)
legit IPs ever on the block list:     3 of 10   (10.244.1.109, 10.244.1.110, 10.244.1.112)
attack windows with an attacker IP on the list: 30 of 30
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73507 requests, 0 failed (0.00%)
Prometheus (approximate):       73499.2 requests, 0.0 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261202-235746-0-n8zdr http_req_duration..............: avg=2.86ms p(50)=2.84ms p(90)=4.29ms p(95)=5.18ms p(99)=9.02ms max=119.47ms
  k6m-ss-users-20261202-235746-1-wzxmz http_req_duration..............: avg=2.67ms p(50)=2.61ms p(90)=4.03ms p(95)=5.14ms p(99)=10.22ms max=194.48ms
  k6m-ss-users-20261202-235746-2-pl4rh http_req_duration..............: avg=3.1ms p(50)=3.04ms p(90)=4.79ms p(95)=5.85ms p(99)=10.46ms max=198.71ms
  k6m-ss-users-20261202-235746-3-qs88l http_req_duration..............: avg=2.86ms p(50)=2.79ms p(90)=4.35ms p(95)=5.45ms p(99)=10.49ms max=132.29ms
  k6m-ss-users-20261202-235746-4-fsjbk http_req_duration..............: avg=2.96ms p(50)=2.9ms p(90)=4.54ms p(95)=5.63ms p(99)=10.56ms max=197.05ms
  k6m-ss-users-20261202-235746-0-n8zdr http_req_failed................: 0.00% 0 out of 14708
  k6m-ss-users-20261202-235746-1-wzxmz http_req_failed................: 0.00% 0 out of 14699
  k6m-ss-users-20261202-235746-2-pl4rh http_req_failed................: 0.00% 0 out of 14709
  k6m-ss-users-20261202-235746-3-qs88l http_req_failed................: 0.00% 0 out of 14709
  k6m-ss-users-20261202-235746-4-fsjbk http_req_failed................: 0.00% 0 out of 14682
```

## Attack (k6)
```
  k6-ss-attack-flood-20261202-235847-7962x http_req_duration..............: avg=160.21µs p(50)=107.12µs p(90)=205.88µs p(95)=289.83µs p(99)=729.25µs max=90.33ms
  k6-ss-attack-flood-20261202-235847-7962x http_req_failed................: 99.95% 167926 out of 167999
```
