# Exp 1 - Baseline (legit traffic only)

```
experiment: Exp 1 - Baseline (legit traffic only)
hpa: naive   block_attack: false   noise_fp: 0   noise_fn: 0
legit:  RATE=400 DURATION=5m MAXVU=1000 PREALLOC=400
attack: none (starts 60s after legit)
started: Wed Oct 28 12:04:06 CET 2026
```

## Scaling
```
max_replicas=4
time_to_max_s=41
pod_minutes=30.8
extra_pod_minutes=21.8
```

## Events
```
+   0s  legit traffic start (RATE=400 DURATION=5m MAXVU=1000 PREALLOC=400)
+ 315s  legit traffic finished
+ 547s  run end
```

## Legit users (k6)
```
http_req_duration..............: avg=109.85ms min=2.29ms med=8.77ms p(90)=277.78ms p(95)=464.58ms p(99)=1.85s max=3.54s
http_req_failed................: 0.00%  0 out of 117412
http_reqs......................: 117412 387.574052/s
dropped_iterations.............: 2589   8.546224/s
```
