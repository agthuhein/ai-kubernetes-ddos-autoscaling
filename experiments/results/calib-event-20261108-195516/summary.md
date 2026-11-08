# Calibration: event-service (2026-11-08T19:00:35Z)

1 replica, CPU limit 1, k6 profile 'users', job k6-ss-calibrate-20261108-195516

```
=== CALIBRATION (profile=users, 45s per step) ===
 target achieved       P50       P90       P95       P99  errors dropped  verdict
  req/s    req/s
   100      102      3 ms      7 ms     13 ms     54 ms    0.0%       5   OK
   200      203      3 ms      6 ms      9 ms     25 ms    0.0%      33   OK
   300      305      3 ms     17 ms     64 ms    277 ms    0.0%     129   OK
   400      404      3 ms     18 ms     51 ms    156 ms    0.0%     214   OK
   500      457    431 ms    1.89 s    2.48 s    5.38 s    1.1%    2512   overloaded
   600      327    1.78 s    4.49 s    6.04 s   10.00 s    5.2%   12535   overloaded

"OK" = achieved >= 95% of target, errors < 1%, P95 < 250 ms
Capacity of one pod: about 400 req/s  ->  suggested HPA target: 200 req/s per pod (50%)
=== END ===

Average CPU per step (millicores, 2nd half of each step):
  req/s             mysql      user-service           gateway     event-service   booking-service
    100             176m               42m               76m              173m               66m 
    200             250m               27m              116m              218m               63m 
    300             476m              153m              182m              360m               96m 
    400             613m               87m              245m              455m              117m 
    500             865m              879m              380m              899m              189m 
    600             938m              955m              481m              956m              252m 
```
