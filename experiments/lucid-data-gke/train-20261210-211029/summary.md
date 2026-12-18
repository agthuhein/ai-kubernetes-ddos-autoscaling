# LUCID recording: train

```
recording: train   (LUCID training / test data)
proxy: block_attack=false   hpa: naive (target 200 req/s per pod)
legit:  ss-users.js 5 pods x (RATE=20 HOLD=480 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 1 pod (1 IP) x 800 req/s = 800 req/s (RATE=800 RAMP=180 DURATION=300, starts 60s after legit)
capture: tcpdump on the gateway pod, client <-> proxy port 8080, snaplen 65535
started: Thu 10 Dec 2026 21:10:30 CET
```

## Capture
```
packets captured: 906232   dropped by kernel: 0   (should be 0)
file: capture.pcap.gz  97 MB  (uncompressed 657 MB)
attacker range (label): 10.68.3.0/24   legit range: 10.68.2.0/24   gateway: 10.68.1.22
```

## Traffic (k6 totals)
```
legit:  49059 requests, 13 failed
attack: 164205 requests, 44 failed
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  63s  attack start (1 pod (1 IP) x 800 req/s)
+ 378s  attack finished
+ 489s  legit traffic finished
+ 495s  recording end
```
