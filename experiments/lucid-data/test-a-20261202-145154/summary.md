# LUCID recording: test-a

```
recording: test-a   (LUCID training / test data, Exp 5 step 1)
proxy: block_attack=false   hpa: naive (target 200 req/s per pod)
legit:  ss-users.js 5 pods x (RATE=20 HOLD=480 MAXVU=200) = 100 req/s
attack: ss-attack-flood.js 1 pod (1 IP) x 800 req/s = 800 req/s (RATE=800 RAMP=180 DURATION=300, starts 60s after legit)
capture: tcpdump on the gateway pod, client <-> proxy port 8080, snaplen 65535
started: Wed  2 Dec 2026 14:51:54 CET
```

## Capture
```
packets captured: 893505   dropped by kernel: 0   (should be 0)
file: capture.pcap.gz  81 MB  (uncompressed 637 MB)
attacker range (label): 10.244.2.0/24   legit range: 10.244.1.0/24   gateway: 10.244.5.13
```

## Traffic (k6 totals)
```
legit:  49074 requests, 183 failed
attack: 159440 requests, 1069 failed
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  60s  attack start (1 pod (1 IP) x 800 req/s)
+ 370s  attack finished
+ 492s  legit traffic finished
+ 497s  recording end
```
