# LUCID recording: test-b

```
recording: test-b   (LUCID training / test data, Exp 5 step 1)
proxy: block_attack=false   hpa: naive (target 200 req/s per pod)
legit:  ss-users.js 5 pods x (RATE=20 HOLD=480 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 32 pods (IPs) x 25 req/s = 800 req/s (RATE=25 RAMP=180 DURATION=300, starts 60s after legit)
capture: tcpdump on the gateway pod, client <-> proxy port 8080, snaplen 65535
started: Wed  2 Dec 2026 15:00:51 CET
```

## Capture
```
packets captured: 900791   dropped by kernel: 0   (should be 0)
file: capture.pcap.gz  97 MB  (uncompressed 680 MB)
attacker range (label): 10.244.2.0/24   legit range: 10.244.1.0/24   gateway: 10.244.5.18
```

## Traffic (k6 totals)
```
legit:  49043 requests, 0 failed
attack: 167971 requests, 0 failed
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  60s  attack start (32 pods (IPs) x 25 req/s)
+ 369s  attack finished
+ 485s  legit traffic finished
+ 490s  recording end
```
