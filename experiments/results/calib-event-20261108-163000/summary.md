# Calibration: event-service (2026-11-08T15:36:53Z)

1 replica, CPU limit 1, k6 profile 'browse', job k6-ss-calibrate-20261108-163000

```
=== CALIBRATION (profile=browse, 45s per step) ===
 target achieved       P50       P90       P95       P99  errors dropped  verdict
  req/s    req/s
    20       20      6 ms     11 ms     14 ms     33 ms    0.0%       0   OK
    40       40      5 ms      8 ms     12 ms     30 ms    0.0%       0   OK
    80       79      4 ms      7 ms     13 ms    129 ms    0.0%      27   OK
   120      120      3 ms      5 ms      8 ms     41 ms    0.0%       8   OK
   160      159      3 ms     11 ms     24 ms    126 ms    0.0%      57   OK
   200      199      3 ms     10 ms     26 ms    112 ms    0.0%      66   OK
   300      299      3 ms      5 ms      8 ms     41 ms    0.0%      61   OK
   400      398      3 ms      5 ms      7 ms     36 ms    0.0%      92   OK

"OK" = achieved >= 95% of target, errors < 1%, P95 < 250 ms
Capacity of one pod: about 400 req/s  ->  suggested HPA target: 200 req/s per pod (50%)
=== END ===

Average CPU per step (millicores, 2nd half of each step):
  req/s             mysql      user-service           gateway     event-service   booking-service
     20              50m                8m               25m              168m               28m 
     40              74m                8m               36m              147m               14m 
     80             150m                7m               73m              296m               27m 
    120             154m                8m               86m              209m               20m 
    160             288m                8m              158m              269m               24m 
    200             352m               12m              197m              336m               21m 
    300             356m                8m              197m              296m               18m 
    400             483m                8m              224m              330m               16m 
```
