# Calibration: event-service (2026-11-08T16:35:31Z)

1 replica, CPU limit 500m, k6 profile 'browse', job k6-ss-calibrate-20261108-172806

```
=== CALIBRATION (profile=browse, 45s per step) ===
 target achieved       P50       P90       P95       P99  errors dropped  verdict
  req/s    req/s
    50       43    2.67 s    4.36 s    4.73 s    5.34 s   46.7%     308   overloaded
   100       77    2.22 s    6.09 s    6.93 s    8.42 s   53.7%    1021   overloaded
   150       98    3.98 s    6.86 s    7.45 s    8.33 s   55.1%    2230   overloaded
   200       77    7.62 s   10.00 s   10.00 s   10.16 s   47.2%    5319   overloaded
   250      131    3.71 s    8.08 s   10.00 s   10.14 s   72.0%    5193   overloaded
   300      223    2.00 s    7.13 s    8.46 s   10.00 s   52.2%    3384   overloaded
   400      182    5.33 s    7.39 s    7.92 s    8.33 s   14.6%    9756   overloaded
   500      203    4.88 s    7.76 s    9.43 s   10.00 s   30.0%   13267   overloaded
   600      205    2.70 s   10.00 s   10.02 s   10.74 s   72.7%   17786   overloaded

"OK" = achieved >= 95% of target, errors < 1%, P95 < 250 ms
Capacity: below the first step - lower LEVELS and run again
=== END ===

Average CPU per step (millicores, 2nd half of each step):
  req/s             mysql      user-service           gateway     event-service   booking-service
     50             109m               15m              102m              501m               16m 
    100             118m               14m              140m              499m               24m 
    150             140m               16m              181m              499m               24m 
    200             164m               19m              176m              500m               16m 
    250             155m               52m              333m              492m               60m 
    300             211m               12m              309m              499m               21m 
    400             303m               10m              210m              500m               10m 
    500             302m               14m              270m              499m               18m 
    600             362m               13m              270m              498m               21m 
```
