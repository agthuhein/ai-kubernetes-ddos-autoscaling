# Exp 2 - Naive HPA under attack

```
experiment: Exp 2 - Naive HPA under attack
hpa: naive   block_attack: false   noise_fp: 0   noise_fn: 0
legit:  RATE=30 DURATION=12m
attack: RATE=600 DURATION=5m RAMP=180 (starts 60s after legit)
started: Wed Oct 28 12:18:30 CET 2026
```

## Scaling
```
max_replicas=5
time_to_max_s=200
pod_minutes=48.4
extra_pod_minutes=35.4
```

## Events
```
+   0s  legit traffic start (RATE=30 DURATION=12m)
+  61s  attack start (RATE=600 DURATION=5m RAMP=180)
+ 731s  legit traffic finished
+ 731s  attack finished
+ 802s  run end
```

## Legit users (k6)
```
http_req_duration..............: avg=1.71s min=2.34ms med=32.49ms p(90)=4.42s p(95)=5.22s p(99)=6.84s max=10.71s
http_req_failed................: 0.01%  3 out of 21144
http_reqs......................: 21144  29.261701/s
dropped_iterations.............: 457    0.632454/s
```

## Attack (k6)
```
http_req_duration..............: avg=2.82s min=0s     med=3.2s  p(90)=5.14s p(95)=5.82s p(99)=7.46s max=12.1s 
http_req_failed................: 0.49%  795 out of 161676
http_reqs......................: 161676 334.39887/s
dropped_iterations.............: 76798  158.843393/s
```
