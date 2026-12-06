# LUCID recording: train-clean

```
recording: train-clean   (LUCID training / test data)
proxy: block_attack=false   hpa: naive (target 200 req/s per pod)
legit:  ss-users.js 5 pods x (RATE=20 HOLD=480 MAXVU=200) = 100 req/s
attack: ss-attack-flood-mixed.js 1 pod (1 IP) x 800 req/s = 800 req/s (RATE=800 RAMP=180 DURATION=300, starts 60s after legit)
capture: tcpdump on the gateway pod, client <-> proxy port 8080, snaplen 65535
started: Sun  6 Dec 2026 16:44:00 CET
```

## Capture
```
packets captured: 922348   dropped by kernel: 0   (should be 0)
file: capture.pcap.gz  97 MB  (uncompressed 636 MB)
attacker range (label): 10.244.1.0/24   legit range: 10.244.4.0/24   gateway: 10.244.5.13
```

## Traffic (k6 totals)
```
legit:  48930 requests, 567 failed
attack: 162892 requests, 2909 failed
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  60s  attack start (1 pod (1 IP) x 800 req/s)
+ 386s  attack finished
+ 501s  legit traffic finished
+ 506s  recording end
```
