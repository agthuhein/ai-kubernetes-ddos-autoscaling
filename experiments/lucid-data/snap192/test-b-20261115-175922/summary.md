# LUCID recording: test-b

```
recording: test-b   (LUCID training / test data, Exp 5 step 1)
proxy: block_attack=false   hpa: naive (target 200 req/s per pod)
legit:  ss-users.js 5 pods x (RATE=20 HOLD=480 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 32 pods (IPs) x 25 req/s = 800 req/s (RATE=25 RAMP=180 DURATION=300, starts 60s after legit)
capture: tcpdump on the gateway pod, client <-> proxy port 8080, snaplen 192
started: Sun Nov 15 17:59:23 CET 2026
```

## Capture
```
packets captured: 955321   dropped by kernel: 0   (should be 0)
file: capture.pcap.gz  39 MB  (uncompressed 146 MB)
attacker range (label): 10.244.1.0/24   legit range: 10.244.4.0/24   gateway: 10.244.2.25
```

## Traffic (k6 totals)
```
legit:  49035 requests, 191 failed
attack: 153356 requests, 1078 failed
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  60s  attack start (32 pods (IPs) x 25 req/s)
+ 378s  attack finished
+ 486s  legit traffic finished
+ 492s  recording end
```
