# Exp 1 - Baseline (legit traffic only)

```
experiment: Exp 1 - Baseline (legit traffic only)
hpa: naive   block_attack: false   noise_fp: 0   noise_fn: 0
legit:  RATE=400 DURATION=5m MAXVU=1000 PREALLOC=400
attack: none (starts 60s after legit)
started: Wed Oct 28 11:03:36 CET 2026
```

## Scaling
```
max_replicas=4
time_to_max_s=32
pod_minutes=31.4
extra_pod_minutes=22.3
```

## Events
```
+   0s  legit traffic start (RATE=400 DURATION=5m MAXVU=1000 PREALLOC=400)
+ 315s  legit traffic finished
+ 557s  run end
```

## Legit users (k6)
```
http_req_duration..............: avg=144.62ms min=2.25ms med=11.43ms max=1.54s p(90)=520.59ms p(95)=790.16ms
http_req_failed................: 0.00%  0 out of 116382
http_reqs......................: 116382 384.176939/s
dropped_iterations.............: 3619   11.946318/s
```
