# SeatSurge Exp 5a - LUCID (adapted model, limit 10 req/s instead of block), concentrated flood (keep-alive)

```
experiment: SeatSurge Exp 5a - LUCID (adapted model, limit 10 req/s instead of block), concentrated flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v2 (model 10t-10n-adapted-v1), action limit to 10 req/s per listed IP (429)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 RECHECK=false TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.244.4.0/24   legit range 10.244.3.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 1 pod x 800 req/s = 800 req/s (RATE=800 RAMP=180 DURATION=300, starts 60s after legit)
started: Thu  3 Dec 2026 22:42:11 CET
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
+ 372s  attack finished
+ 732s  legit traffic finished
+ 743s  run end
```

## Legit users DURING the attack (312 s window)
```
requests=31864.8   failed=0.0
worst P95=234.2 ms   worst P99=267.2 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests from listed IPs:          168537.1 of 168609.4  (100.0 %)
  of these limited (429):                 165564.3  (98.2 % of all attack requests stopped)
legit requests from listed IPs (mistakes): 0.0 of 73906.5  (0.0 %)
  of these limited (429):                 0.0  (0.0 % of all legit requests stopped)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 169391.3, answered 200: 3030.1
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 80 (10 s each)   model per window: median 11 ms, max 56 ms
delay after the end of a window until LUCID decided: median 1.8 s, max 3.0 s
attack connections (samples) flagged: 5,768 of 6,029 (95.7%)
legit connections (samples) flagged:  276 of 7,900 (3.5%)
attacker IPs ever on the block list:  1 of 1   first listed -4 s after attack start (window start)
legit IPs ever on the block list:     0 of 10
attack windows with an attacker IP on the list: 31 of 31
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73609 requests, 0 failed (0.00%)
Prometheus (approximate):       73609.5 requests, 0.0 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261203-224350-4-crkbj http_req_duration..............: avg=3.66ms p(50)=2.8ms p(90)=5.16ms p(95)=7.45ms p(99)=29.94ms max=192.01ms
  k6m-ss-users-20261203-224350-0-j99mv http_req_duration..............: avg=3.62ms p(50)=2.72ms p(90)=5ms p(95)=7.44ms p(99)=32.64ms max=237.76ms
  k6m-ss-users-20261203-224350-1-78bmh http_req_duration..............: avg=3.76ms p(50)=2.8ms p(90)=5.15ms p(95)=7.49ms p(99)=31.51ms max=275.43ms
  k6m-ss-users-20261203-224350-2-zfscp http_req_duration..............: avg=3.74ms p(50)=2.74ms p(90)=5.61ms p(95)=7.99ms p(99)=27.87ms max=272.17ms
  k6m-ss-users-20261203-224350-3-74nns http_req_duration..............: avg=3.64ms p(50)=2.81ms p(90)=4.94ms p(95)=6.79ms p(99)=28.88ms max=268.07ms
  k6m-ss-users-20261203-224350-4-crkbj http_req_failed................: 0.00% 0 out of 14680
  k6m-ss-users-20261203-224350-0-j99mv http_req_failed................: 0.00% 0 out of 14754
  k6m-ss-users-20261203-224350-1-78bmh http_req_failed................: 0.00% 0 out of 14725
  k6m-ss-users-20261203-224350-2-zfscp http_req_failed................: 0.00% 0 out of 14735
  k6m-ss-users-20261203-224350-3-74nns http_req_failed................: 0.00% 0 out of 14715
```

## Attack (k6)
```
  k6-ss-attack-flood-20261203-224450-h2sd9 http_req_duration..............: avg=435.08µs p(50)=117.95µs p(90)=345.34µs p(95)=682.13µs p(99)=5.56ms max=212.7ms 
  k6-ss-attack-flood-20261203-224450-h2sd9 http_req_failed................: 98.19% 164964 out of 167998
```
