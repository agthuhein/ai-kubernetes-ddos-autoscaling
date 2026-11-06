# Exp 1 - Baseline (legit traffic only)

```
experiment: Exp 1 - Baseline (legit traffic only)
hpa: naive   block_attack: false   noise_fp: 0   noise_fn: 0
legit:  RATE=400 DURATION=5m MAXVU=1000 PREALLOC=400
attack: none (starts 60s after legit)
started: Wed Oct 28 18:14:29 CET 2026
```

## Scaling
```
max_replicas=4
time_to_max_s=31   (from run start)
time_to_max_after_attack_s=31
pod_minutes=31.4
extra_pod_minutes=22.3   (pods above 1)
```

## Events
```
+   0s  legit traffic start (RATE=400 DURATION=5m MAXVU=1000 PREALLOC=400)
+ 314s  legit traffic finished
+ 556s  run end
```

## Legit users (k6)
```
http_req_duration..............: avg=72.75ms min=2.2ms med=6.26ms p(90)=96.54ms p(95)=396.22ms p(99)=1.45s max=1.97s
http_req_failed................: 0.00%  0 out of 118095
http_reqs......................: 118095 389.75228/s
dropped_iterations.............: 1905   6.287126/s
```
