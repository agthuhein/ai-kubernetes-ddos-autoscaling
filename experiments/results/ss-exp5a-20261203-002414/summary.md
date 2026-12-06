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
started: Thu  3 Dec 2026 00:24:14 CET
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
+  60s  attack start (1 pod x 800 req/s - keep-alive)
+ 370s  attack finished
+ 730s  legit traffic finished
+ 740s  run end
```

## Legit users DURING the attack (310 s window)
```
requests=31661.3   failed=0.0
worst P95=100.3 ms   worst P99=107.4 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           168125.4 of 168180.5  (100.0 %)
legit requests blocked (403, mistakes):  0.0 of 73697.0  (0.0 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 169367.9, answered 200: 2.0
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 79 (10 s each)   model per window: median 9 ms, max 27 ms
delay after the end of a window until LUCID decided: median 1.6 s, max 2.4 s
attack connections (samples) flagged: 5,828 of 6,028 (96.7%)
legit connections (samples) flagged:  292 of 7,900 (3.7%)
attacker IPs ever on the block list:  1 of 1   first listed -5 s after attack start (window start)
legit IPs ever on the block list:     0 of 10
attack windows with an attacker IP on the list: 31 of 31
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73531 requests, 0 failed (0.00%)
Prometheus (approximate):       73546.2 requests, 0.0 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261203-002553-2-xd2pq http_req_duration..............: avg=2.58ms p(50)=2.55ms p(90)=3.9ms p(95)=4.85ms p(99)=9.27ms max=105.99ms
  k6m-ss-users-20261203-002553-3-hjs47 http_req_duration..............: avg=2.44ms p(50)=2.49ms p(90)=3.63ms p(95)=4.65ms p(99)=9.08ms max=110.76ms
  k6m-ss-users-20261203-002553-4-2g229 http_req_duration..............: avg=2.41ms p(50)=2.46ms p(90)=3.59ms p(95)=4.5ms p(99)=8.55ms max=105.26ms
  k6m-ss-users-20261203-002553-0-6pqct http_req_duration..............: avg=2.79ms p(50)=2.71ms p(90)=4.18ms p(95)=5.16ms p(99)=9.74ms max=86.52ms 
  k6m-ss-users-20261203-002553-1-zfpj9 http_req_duration..............: avg=2.54ms p(50)=2.54ms p(90)=3.86ms p(95)=4.83ms p(99)=9.14ms max=117.62ms
  k6m-ss-users-20261203-002553-2-xd2pq http_req_failed................: 0.00% 0 out of 14691
  k6m-ss-users-20261203-002553-3-hjs47 http_req_failed................: 0.00% 0 out of 14696
  k6m-ss-users-20261203-002553-4-2g229 http_req_failed................: 0.00% 0 out of 14729
  k6m-ss-users-20261203-002553-0-6pqct http_req_failed................: 0.00% 0 out of 14699
  k6m-ss-users-20261203-002553-1-zfpj9 http_req_failed................: 0.00% 0 out of 14716
```

## Attack (k6)
```
  k6-ss-attack-flood-20261203-002653-gllfw http_req_duration..............: avg=141.15µs p(50)=105µs p(90)=189.04µs p(95)=263.33µs p(99)=579.96µs max=32.42ms
  k6-ss-attack-flood-20261203-002653-gllfw http_req_failed................: 99.96% 167944 out of 167999
```
