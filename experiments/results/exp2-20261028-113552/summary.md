# Exp 2 - Naive HPA under attack

```
experiment: Exp 2 - Naive HPA under attack
hpa: naive   block_attack: false   noise_fp: 0   noise_fn: 0
legit:  RATE=30 DURATION=12m
attack: RATE=600 DURATION=5m RAMP=180 (starts 60s after legit)
started: Wed Oct 28 11:35:52 CET 2026
```

## Scaling
```
max_replicas=5
time_to_max_s=209
pod_minutes=51.1
extra_pod_minutes=37.2
```

## Events
```
+   0s  legit traffic start (RATE=30 DURATION=12m)
+  60s  attack start (RATE=600 DURATION=5m RAMP=180)
+ 732s  legit traffic finished
+ 732s  attack finished
+ 853s  run end
```

## Legit users (k6)
```
http_req_duration..............: avg=1.73s min=2.4ms med=20.3ms max=18.32s p(90)=4.54s p(95)=5.67s
http_req_failed................: 0.10%  21 out of 21000
http_reqs......................: 21000  29.053943/s
dropped_iterations.............: 600    0.830113/s
```

## Attack (k6)
```
http_req_duration..............: avg=2.73s min=0s      med=3.17s max=17.5s  p(90)=5.2s  p(95)=6.13s
http_req_failed................: 1.65%  2712 out of 163522
http_reqs......................: 163522 335.32029/s
dropped_iterations.............: 74974  153.742636/s
```
