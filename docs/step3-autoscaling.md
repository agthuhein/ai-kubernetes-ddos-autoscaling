# Step 3 — Autoscaling (CPU baseline + request-rate primary)

Goal: attach an HPA to **productpage** and watch it scale. Two HPAs are
provided; **run one at a time** (two HPAs on one Deployment fight each other).

- **RPS HPA (primary)** — scales on requests/sec per pod. In Step 3 this counts
  *all* requests, so it is the "naive" autoscaler that a flood will fool. The
  legit-only version arrives with the proxy sidecar in Step 4.
- **CPU HPA (baseline)** — scales on CPU. productpage is not CPU-bound, so this
  is expected to barely scale. That under-scaling is a documented result.

## How the RPS metric is produced

```
productpage pods ──/metrics──► Prometheus (PodMonitor)
        request_result{destination_app="details"}  (1 per page view)
                               │
                 Prometheus Adapter  → custom metric: http_requests_per_second (per pod)
                               │
                       RPS HorizontalPodAutoscaler
```

No proxy is needed yet — productpage already exposes the counter.

## One-time: install the plumbing

`make cluster` now also applies the PodMonitor and installs the Prometheus
Adapter. Re-run it once:

```bash
make cluster
```

Then generate a little traffic so the metric exists, and confirm it:

```bash
make normal ARGS="RATE=20 DURATION=30s"
make metric-check     # should print a value for http_requests_per_second
```

If `metric-check` is empty, wait ~30s (the adapter polls Prometheus) and retry.

## Watch it scale

Open two terminals.

**Terminal A — watch the HPA and pods:**
```bash
make hpa-watch
```

**Terminal B — turn on one HPA, then drive load:**
```bash
make hpa-rps                               # primary: request-rate HPA
make normal     ARGS="RATE=400 DURATION=5m"    # should scale OUT
# or
make flashcrowd                                # surge then settle
# or
make attack     ARGS="RATE=800 DURATION=5m"    # naive HPA scales on the flood
```

In Terminal A you should see `REPLICAS` climb for productpage as RPS passes
100/pod, then settle back a couple of minutes after load stops.

Then compare the baseline:
```bash
make hpa-cpu                                   # baseline: CPU HPA
make normal ARGS="RATE=400 DURATION=5m"        # expect little/no scaling
```

Turn it off when done:
```bash
make hpa-off
```

## What to record for the thesis

For each run (RPS vs CPU, under normal / flashcrowd / attack):
- productpage `REPLICAS` over time (from `hpa-watch` or Grafana),
- the HPA's current metric value (`kubectl -n bookinfo describe hpa productpage`),
- p95 latency and error rate for the legitimate users (k6 summary).

Key Step 3 observations to expect:
- **RPS HPA under a flood** scales up even though the traffic is an attack —
  this is the problem the detector (Steps 4–6) will fix.
- **CPU HPA** barely scales for any scenario — motivates using RPS.

## Tuning

- Per-pod target is `averageValue: "100"` in `k8s/autoscaling/hpa-rps.yaml`.
  Lower it to scale sooner, raise it to scale later. Re-apply with `make hpa-rps`.
- `maxReplicas: 10` is the ceiling in both HPA files.
