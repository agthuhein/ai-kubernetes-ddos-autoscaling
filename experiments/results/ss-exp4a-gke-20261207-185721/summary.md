# SeatSurge Exp 4a - LUCID (public model), concentrated flood (keep-alive)

```
experiment: SeatSurge Exp 4a - LUCID (public model), concentrated flood (keep-alive)
target: event-service pods
hpa: legit (= not blocked by LUCID)   target: 200 req/s per pod
detector: LUCID sidecar lucid-detector:v1 (model 10t-10n-public-v1), action block (403)
lucid: THRESHOLD=0.5 IP_RULE=majority CONSECUTIVE=1 BLOCK_TTL=30 RECHECK=false TIME_WINDOW=10 MAX_FLOW_LEN=10 SNAPLEN=65535 CAPTURE=ring WORKERS=3
truth (only for counting mistakes): attack range 10.24.3.0/24   legit range 10.24.2.0/24
legit:  ss-users.js 5 pods x (RATE=20 HOLD=720 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 1 pod x 800 req/s = 800 req/s (RATE=800 RAMP=180 DURATION=300, starts 60s after legit)
started: Mon  7 Dec 2026 18:57:22 CET
```

## Scaling (event-service)
```
max_replicas=5
time_to_max_s=282   (from legit start)
time_to_max_after_attack_s=220
pod_minutes=33.8
extra_pod_minutes=22.7   (pods above 1)
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  62s  attack start (1 pod x 800 req/s - keep-alive)
+ 374s  attack finished
+ 736s  legit traffic finished
+ 747s  run end
```

## Legit users DURING the attack (312 s window)
```
requests=31779.2   failed=3.6
worst P95=5180.0 ms   worst P99=5180.0 ms   (worst moment during the attack, worst of all legit IPs)
```

## LUCID decisions applied by the proxy (whole run, all backends)
```
attack requests blocked (403):           0.0 of 167684.4  (0.0 %)
legit requests blocked (403, mistakes):  0.0 of 74167.0  (0.0 %)
proxy could not reach the sidecar (polls): 0.0
k6 cross-check (attacker side): sent 168135.6, answered 200: 168067.6
```

## LUCID sidecar (its own log, per 10 s window)
```
windows: 81 (10 s each)   model per window: median 33 ms, max 605 ms
delay after the end of a window until LUCID decided: median 2.2 s, max 20.2 s   <- detector fell behind real time
attack connections (samples) flagged: 1,964 of 23,051 (8.5%)
legit connections (samples) flagged:  442 of 11,803 (3.7%)
attacker IPs ever on the block list:  0 of 1
legit IPs ever on the block list:     0 of 10
attack windows with an attacker IP on the list: 0 of 30
```

## Legit users (whole run)
```
k6 end-of-test totals (exact):  73472 requests, 251 failed (0.34%)
Prometheus (approximate):       73358.8 requests, 158.5 failed
```
k6 summary of each legit pod (= one client IP):
```
  k6m-ss-users-20261207-185907-0-xsbwg http_req_duration..............: avg=200.48ms p(50)=7.39ms p(90)=403.64ms p(95)=2s p(99)=2.88s max=4.85s
  k6m-ss-users-20261207-185907-1-k6zd4 http_req_duration..............: avg=198.73ms p(50)=7.77ms p(90)=370.71ms p(95)=2s p(99)=3.03s max=5.18s
  k6m-ss-users-20261207-185907-2-2jjdm http_req_duration..............: avg=199.26ms p(50)=7.29ms p(90)=369.31ms p(95)=2s p(99)=2.89s max=4.9s 
  k6m-ss-users-20261207-185907-3-9mg5s http_req_duration..............: avg=207.88ms p(50)=7.63ms p(90)=535.06ms p(95)=2s p(99)=2.97s max=4.77s
  k6m-ss-users-20261207-185907-4-pdqk7 http_req_duration..............: avg=208.84ms p(50)=7.48ms p(90)=522.77ms p(95)=2s p(99)=2.99s max=4.72s
  k6m-ss-users-20261207-185907-0-xsbwg http_req_failed................: 0.35% 52 out of 14690
  k6m-ss-users-20261207-185907-1-k6zd4 http_req_failed................: 0.33% 49 out of 14709
  k6m-ss-users-20261207-185907-2-2jjdm http_req_failed................: 0.33% 49 out of 14692
  k6m-ss-users-20261207-185907-3-9mg5s http_req_failed................: 0.32% 48 out of 14682
  k6m-ss-users-20261207-185907-4-pdqk7 http_req_failed................: 0.36% 53 out of 14699
```

## Attack (k6)
```
  k6-ss-attack-flood-20261207-190009-gkj2k http_req_duration..............: avg=488.31ms p(50)=23.01ms p(90)=2s p(95)=2.72s p(99)=3.6s max=5.83s
  k6-ss-attack-flood-20261207-190009-gkj2k http_req_failed................: 0.03% 66 out of 166745
  k6-ss-attack-flood-20261207-190009-gkj2k dropped_iterations.............: 1252 4.154843/s
```
