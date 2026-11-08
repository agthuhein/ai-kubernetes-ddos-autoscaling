# Calibration: event-service (2026-11-08T17:13:03Z)

1 replica, CPU limit 1, k6 profile 'browse', job k6-ss-calibrate-20261108-180616

```
=== CALIBRATION (profile=browse, 45s per step) ===
 target achieved       P50       P90       P95       P99  errors dropped  verdict
  req/s    req/s
   100      100      4 ms      7 ms     11 ms     30 ms    0.0%       3   OK
   200      199      3 ms      5 ms      7 ms     24 ms    0.0%      23   OK
   300      299      3 ms      5 ms      8 ms     24 ms    0.0%      57   OK
   400      385      3 ms      6 ms     15 ms    266 ms    0.0%     689   OK
   500      478      3 ms      8 ms     28 ms    358 ms    0.0%     986   OK
   600      596      3 ms      7 ms     16 ms     77 ms    0.0%     171   OK
   800      581      4 ms    2.96 s    4.42 s    6.19 s    0.9%    9857   overloaded
  1000      378    2.09 s    4.20 s    7.32 s    9.88 s   13.6%   27986   overloaded

"OK" = achieved >= 95% of target, errors < 1%, P95 < 250 ms
Capacity of one pod: about 600 req/s  ->  suggested HPA target: 300 req/s per pod (50%)
=== END ===

Average CPU per step (millicores, 2nd half of each step):
  req/s             mysql      user-service           gateway     event-service   booking-service
    100             160m               10m               66m              330m               24m 
    200             246m                7m               95m              318m               21m 
    300             331m               12m              126m              265m               20m 
    400             468m               14m              198m              398m               24m 
    500             545m                7m              209m              410m               17m 
    600             704m                6m              244m              487m               23m 
    800             986m               14m              367m              619m               21m 
   1000             946m               16m              226m              992m               55m 
```
