# Exp 3 - Perfect detector (block attack, scale on legit)

```
experiment: Exp 3 - Perfect detector (block attack, scale on legit)
hpa: legit   block_attack: true   noise_fp: 0   noise_fn: 0
legit:  RATE=30 DURATION=12m
attack: RATE=600 DURATION=5m RAMP=180 (starts 60s after legit)
started: Wed Oct 28 13:00:07 CET 2026
```

## Scaling
```
max_replicas=1
time_to_max_s=0   (from run start)
time_to_max_after_attack_s=-60
pod_minutes=12.1
extra_pod_minutes=0.0   (pods above 1)
```

## Events
```
+   0s  legit traffic start (RATE=30 DURATION=12m)
+  60s  attack start (RATE=600 DURATION=5m RAMP=180)
+ 548s  attack finished
+ 731s  legit traffic finished
+ 741s  run end
```

## Legit users (k6)
```
http_req_duration..............: avg=7.9ms min=2.92ms med=5.24ms p(90)=11.55ms p(95)=16.16ms p(99)=58.3ms max=420.81ms
http_req_failed................: 0.00%  0 out of 21579
http_reqs......................: 21579  29.860072/s
dropped_iterations.............: 22     0.030443/s
```

## Attack (k6)
```
http_req_duration....: avg=3.12ms  min=0s       med=159.37µs p(90)=8.19ms p(95)=18.57ms  p(99)=48.34ms  max=188.19ms
http_req_failed......: 100.00% 231715 out of 231715
http_reqs............: 231715  482.489597/s
dropped_iterations...: 6369    13.261879/s
```
