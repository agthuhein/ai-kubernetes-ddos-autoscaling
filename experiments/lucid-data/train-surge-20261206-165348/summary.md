# LUCID recording: train-surge

```
recording: train-surge   (LUCID training / test data)
proxy: block_attack=false   hpa: naive (target 200 req/s per pod)
legit:  ss-users.js 5 pods x (BASE=20 RATE=100 RAMP_UP=60 HOLD=240 RAMP_DOWN=60 MAXVU=200) = surge 100 -> 500 req/s
attack: none
capture: tcpdump on the gateway pod, client <-> proxy port 8080, snaplen 65535
started: Sun  6 Dec 2026 16:53:49 CET
```

## Capture
```
packets captured: 650041   dropped by kernel: 0   (should be 0)
file: capture.pcap.gz  63 MB  (uncompressed 495 MB)
attacker range (label): 10.244.1.0/24   legit range: 10.244.4.0/24   gateway: 10.244.5.17
```

## Traffic (k6 totals)
```
legit:  159238 requests, 0 failed
attack: ?
```

## Events
```
+   0s  legit surge start (5 IPs - surge 100 -> 500 req/s)
+ 365s  legit traffic finished
+ 370s  recording end
```
