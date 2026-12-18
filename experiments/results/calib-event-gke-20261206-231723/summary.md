# Calibration: event-service (2026-12-06T22:24:09Z)

1 replica, CPU limit 1, k6 profile 'users', job k6-ss-calibrate-20261206-231723

```
=== CALIBRATION (profile=users, 45s per step) ===
 target achieved       P50       P90       P95       P99  errors dropped  verdict
  req/s    req/s
    20       21      9 ms     12 ms     13 ms     55 ms    0.0%       0   OK
    40       41      9 ms     11 ms     12 ms     20 ms    0.0%       0   OK
    80       82      8 ms     11 ms     14 ms     19 ms    0.0%       0   OK
   120      122      7 ms     10 ms     11 ms     16 ms    0.0%       0   OK
   160      163      7 ms     10 ms     11 ms     14 ms    0.0%       0   OK
   200      204      7 ms     10 ms     11 ms     13 ms    0.0%       0   OK
   300      306      7 ms     10 ms     11 ms     30 ms    0.0%       9   OK
   400      407      8 ms     12 ms     35 ms     80 ms    0.0%      30   OK

"OK" = achieved >= 95% of target, errors < 1%, P95 < 250 ms
Capacity of one pod: about 400 req/s  ->  suggested HPA target: 200 req/s per pod (50%)
=== END ===

Average CPU per step (millicores, 2nd half of each step):
  req/s             mysql      user-service           gateway     event-service   booking-service
     20              70m               30m               21m              120m               46m 
     40              85m                9m               29m              128m               40m 
     80             202m               11m               79m              299m               98m 
    120             251m               15m               93m              294m              126m 
    160             423m               16m              147m              303m              124m 
    200             476m               14m              165m              338m              124m 
    300             702m               24m              224m              455m              131m 
    400            1008m               52m              324m              707m              181m 
```
