# LUCID recording: test-d

```
recording: test-d   (LUCID training / test data, Exp 5 step 1)
proxy: block_attack=false   hpa: naive (target 200 req/s per pod)
legit:  ss-users.js 5 pods x (RATE=20 HOLD=480 MAXVU=200) = 100 req/s
attack: ss-attack-flood-noreuse.js 32 pods (IPs) x 25 req/s = 800 req/s (RATE=25 RAMP=180 DURATION=300, starts 60s after legit)
capture: tcpdump on the gateway pod, client <-> proxy port 8080, snaplen 65535
started: Wed  2 Dec 2026 15:49:31 CET
```

## Capture
```
packets captured: 1418663   dropped by kernel: 0   (should be 0)
file: capture.pcap.gz  97 MB  (uncompressed 526 MB)
attacker range (label): 10.244.2.0/24   legit range: 10.244.1.0/24   gateway: 10.244.5.28
```

## Traffic (k6 totals)
```
legit:  48968 requests, 2734 failed
attack: 109528 requests, 10621 failed
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  60s  attack start (32 pods (IPs) x 25 req/s)
+ 372s  attack finished
+ 489s  legit traffic finished
+ 494s  recording end
```
