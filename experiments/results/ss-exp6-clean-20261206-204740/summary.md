# SeatSurge Exp 6 - LUCID (clean model), legitimate traffic surge, NO attack

```
experiment: SeatSurge Exp 6 - LUCID (clean model), legitimate traffic surge, NO attack
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v3 (model 10t-10n-clean-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 RECHECK=false TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.244.1.0/24   legit range 10.244.4.0/24
legit:  ss-users.js 5 pods x (BASE=20 RATE=120 RAMP_UP=120 HOLD=180 RAMP_DOWN=60 MAXVU=200) = surge 100 -> 600 req/s
attack: none
started: Sun  6 Dec 2026 20:47:40 CET
```

## Scaling (event-service)
```
max_replicas=3
time_to_max_s=245   (from legit start)
time_to_max_after_attack_s=245
pod_minutes=12.6
extra_pod_minutes=5.2   (pods above 1)
```

## Events
```
+   0s  legit surge start (5 IPs - surge 100 -> 600 req/s)
+ 366s  legit traffic finished
+ 457s  run end
```

## Legit users DURING the surge (366 s window)
```
requests=170885.2   failed=133336.5
worst P95=9170.8 ms   worst P99=9878.2 ms   (worst moment during the surge, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           0.0 of 0.0  (?)
legit requests blocked (403, mistakes):  132367.8 of 169799.4  (78.0 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 0.0, answered 200: 0.0
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 46 (10 s each)   model per window: median 16 ms, max 828 ms
delay after the end of a window until LUCID decided: median 1.6 s, max 16.4 s   <- detector fell behind real time
attack connections (samples) flagged: 0 of 0 (0.0%)
legit connections (samples) flagged:  6,347 of 14,356 (44.2%)
attacker IPs ever on the block list:  0 of 0
legit IPs ever on the block list:     5 of 10   (10.244.4.89, 10.244.4.90, 10.244.4.91, 10.244.4.92, 10.244.4.93)
attack windows with an attacker IP on the list: 0 of 37
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  169239 requests, 132132 failed (78.07%)
Prometheus (approximate):       171204.8 requests, 133336.5 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261206-204919-4-zm56z http_req_duration..............: avg=119.67ms p(50)=213.66µs p(90)=68.95ms p(95)=914.74ms p(99)=2.64s max=6.85s
  k6m-ss-users-20261206-204919-0-bjzsb http_req_duration..............: avg=122.23ms p(50)=185.08µs p(90)=77.39ms p(95)=960.6ms p(99)=2.66s max=6.13s
  k6m-ss-users-20261206-204919-1-n6q7l http_req_duration..............: avg=119.73ms p(50)=218.2µs p(90)=69.24ms p(95)=914.06ms p(99)=2.63s max=6.42s
  k6m-ss-users-20261206-204919-2-mgkm4 http_req_duration..............: avg=119.79ms p(50)=197.54µs p(90)=69.04ms p(95)=937.74ms p(99)=2.61s max=6.22s
  k6m-ss-users-20261206-204919-3-jt6q8 http_req_duration..............: avg=121.24ms p(50)=211.87µs p(90)=98.66ms p(95)=935.71ms p(99)=2.63s max=6.21s
  k6m-ss-users-20261206-204919-4-zm56z http_req_failed................: 79.12% 26757 out of 33816
  k6m-ss-users-20261206-204919-0-bjzsb http_req_failed................: 79.12% 26814 out of 33890
  k6m-ss-users-20261206-204919-1-n6q7l http_req_failed................: 79.12% 26767 out of 33830
  k6m-ss-users-20261206-204919-2-mgkm4 http_req_failed................: 79.14% 26790 out of 33849
  k6m-ss-users-20261206-204919-3-jt6q8 http_req_failed................: 73.85% 25004 out of 33854
```

## Attack (k6)
```
no attack in this run (legitimate surge only)
```
