# Calibration: event-service (2026-11-08T16:47:46Z)

1 replica, CPU limit 1, k6 profile 'browse', job k6-ss-calibrate-20261108-174109

```
=== CALIBRATION (profile=browse, 45s per step) ===
 target achieved       P50       P90       P95       P99  errors dropped  verdict
  req/s    req/s
   100       98      4 ms     11 ms     89 ms    617 ms    0.0%      71   OK
   200      200      3 ms      5 ms      7 ms     16 ms    0.0%       6   OK
   300      289      3 ms      8 ms     28 ms    267 ms    0.0%     485   OK
   400      399      3 ms      5 ms      8 ms     22 ms    0.0%      52   OK
   500      474      3 ms     10 ms     23 ms     69 ms    2.1%    1192   overloaded
   600      486      3 ms     38 ms     86 ms    367 ms    7.2%    5145   overloaded
   700      482      6 ms    176 ms    341 ms    843 ms    9.5%    9803   overloaded
   800      502     74 ms    441 ms    565 ms    834 ms    8.8%   13168   overloaded

"OK" = achieved >= 95% of target, errors < 1%, P95 < 250 ms
Capacity of one pod: about 400 req/s  ->  suggested HPA target: 200 req/s per pod (50%)
=== END ===

Average CPU per step (millicores, 2nd half of each step):
  req/s             mysql      user-service           gateway     event-service   booking-service
    100             144m               10m              102m              304m                9m 
    200             249m                7m              158m              366m               10m 
    300             394m                8m              234m              355m               18m 
    400             534m                8m              261m              387m                9m 
    500             635m                8m              331m              460m                8m 
    600             588m                8m              263m              393m                9m 
    700             781m               12m              371m              550m               16m 
    800             835m               13m              410m              556m               19m 
```
