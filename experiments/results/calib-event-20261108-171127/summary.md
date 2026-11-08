# Calibration: event-service (2026-11-08T16:16:45Z)

1 replica, CPU limit 1, k6 profile 'browse', job k6-ss-calibrate-20261108-171127

```
=== CALIBRATION (profile=browse, 45s per step) ===
 target achieved       P50       P90       P95       P99  errors dropped  verdict
  req/s    req/s
   400      376     16 ms    227 ms    283 ms    640 ms    0.0%    1086   overloaded
   600      305    2.35 s    4.93 s    5.83 s    9.96 s    1.7%   13272   overloaded
   800      429    2.08 s    3.22 s    4.08 s    5.59 s    0.5%   16700   overloaded
  1000      427    1.81 s    3.61 s    4.48 s    6.19 s    5.8%   25806   overloaded
  1200      426    2.18 s    3.41 s    3.90 s    4.96 s    0.3%   34808   overloaded
  1500      263    3.68 s    5.97 s    6.76 s    8.72 s    7.9%   55682   overloaded

"OK" = achieved >= 95% of target, errors < 1%, P95 < 250 ms
Capacity: below the first step - lower LEVELS and run again
=== END ===

Average CPU per step (millicores, 2nd half of each step):
  req/s             mysql      user-service           gateway     event-service   booking-service
    400             663m               12m              406m              574m               36m 
    600             666m               20m              518m              780m               68m 
    800             997m               11m              503m              717m               25m 
   1000             898m               16m              464m              624m               26m 
   1200             989m               17m              532m              799m               42m 
   1500             848m               24m              620m              848m               48m 
```
