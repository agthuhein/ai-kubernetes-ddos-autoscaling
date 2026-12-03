# LUCID recording: test-a

```
recording: test-a   (LUCID training / test data, Exp 5 step 1)
proxy: block_attack=false   hpa: naive (target 200 req/s per pod)
legit:  ss-users.js 5 pods x (RATE=20 HOLD=480 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 1 pod (1 IP) x 800 req/s = 800 req/s (RATE=800 RAMP=180 DURATION=300, starts 60s after legit)
capture: tcpdump on the gateway pod, client <-> proxy port 8080, snaplen 192
started: Sun Nov 15 17:49:46 CET 2026
```

## Capture
```
packets captured: 943013   dropped by kernel: 0   (should be 0)
file: capture.pcap.gz  36 MB  (uncompressed 140 MB)
attacker range (label): 10.244.1.0/24   legit range: 10.244.4.0/24   gateway: 10.244.2.20
```

## Traffic (k6 totals)
```
legit:  49049 requests, 0 failed
attack: 167492 requests, 2 failed
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  61s  attack start (1 pod (1 IP) x 800 req/s)
+ 365s  attack finished
+ 491s  legit traffic finished
+ 496s  recording end
```
