# LUCID recording: test-c

```
recording: test-c   (LUCID training / test data, Exp 5 step 1)
proxy: block_attack=false   hpa: naive (target 200 req/s per pod)
legit:  ss-users.js 5 pods x (RATE=20 HOLD=480 MAXVU=200) = 100 req/s
attack: ss-attack-flood-noreuse.js 1 pod (1 IP) x 800 req/s = 800 req/s (RATE=800 RAMP=180 DURATION=300, starts 60s after legit)
capture: tcpdump on the gateway pod, client <-> proxy port 8080, snaplen 65535
started: Wed  2 Dec 2026 15:37:47 CET
```

## Capture
```
packets captured: 2057112   dropped by kernel: 0   (should be 0)
file: capture.pcap.gz  113 MB  (uncompressed 775 MB)
attacker range (label): 10.244.2.0/24   legit range: 10.244.1.0/24   gateway: 10.244.5.23
```

## Traffic (k6 totals)
```
legit:  49051 requests, 12 failed
attack: 167678 requests, 0 failed
```

## Events
```
+   0s  legit traffic start (5 IPs x 20 req/s)
+  61s  attack start (1 pod (1 IP) x 800 req/s)
+ 371s  attack finished
+ 493s  legit traffic finished
+ 498s  recording end
```
