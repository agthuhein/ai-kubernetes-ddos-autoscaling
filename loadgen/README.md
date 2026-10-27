# Step 2 — Traffic generators (k6)

All traffic is generated **inside the cluster** by k6, running as a Job on a
specific node so its source IP falls in that node's range:

| Node role | Traffic | IP range (see `cluster/testbed-ips.env`) |
|---|---|---|
| `legit-load` | normal users, flash crowd, calibration | `LEGIT_CIDR` |
| `attack-load` | HTTP flood (**lab only**) | `ATTACK_CIDR` |

Because legit and attack traffic come from different ranges, later steps can
score a detector against ground truth.

> The flood script is a plain high-rate HTTP GET against the Bookinfo app in
> **this local cluster only**. Never point it at anything else.

## One-time: let k6 push metrics to Prometheus

The scripts stream per-request metrics to Prometheus via remote write. That
receiver is enabled in `k8s/monitoring/monitoring-values.yaml`. Apply it once:

```bash
make cluster          # re-runs the helm upgrade with the new value
```

## Scripts

| Script | Scenario | Key env vars (defaults) |
|---|---|---|
| `k6/users-normal.js` | steady baseline | `RATE=30`, `DURATION=5m` |
| `k6/users-flashcrowd.js` | legitimate surge | `BASE_RATE=30`, `PEAK_RATE=300` |
| `k6/attack-http-flood.js` | HTTP flood | `RATE=800`, `DURATION=5m` |
| `k6/calibrate.js` | find one pod's capacity | `START_RATE=10`, `STEP=20`, `STEPS=10` |

## Running

```bash
make normal                                   # defaults
make normal     ARGS="RATE=50 DURATION=3m"    # override
make flashcrowd ARGS="PEAK_RATE=400"
make attack     ARGS="RATE=1000 DURATION=5m"  # lab only
make calibrate
make loadgen-clean                            # delete finished jobs
```

Or call the runner directly:

```bash
loadgen/run-k6.sh users-normal.js legit-load RATE=40 DURATION=4m
```

The k6 summary prints when the Job ends. Live metrics appear in Grafana
(`make grafana`) — filter by the labels `traffic` (legit/attack),
`profile`, and `endpoint`.

## Suggested order

1. `make calibrate` against a single fixed productpage replica (HPA off) to
   find roughly how many req/s one pod serves. Use that to set `RATE` values
   and, later, the HPA target.
2. `make normal` on its own — confirm it stays healthy (low errors, low p95).
3. `make flashcrowd` — confirm the surge is served once enough pods exist
   (manually scaled for now; the HPA arrives in Step 3).
4. `make attack` — confirm the flood drives CPU up. This is the behaviour the
   later detectors are meant to stop from causing scale-up.
