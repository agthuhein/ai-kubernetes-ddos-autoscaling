# AI-filtered Kubernetes autoscaling under DDoS

Master's thesis testbed: how the Kubernetes HPA behaves under HTTP-flood attacks when
traffic is filtered by a detector (perfect / imperfect / LUCID) or by rate limiting.

- `cluster/` – kind cluster (ai-ddos-lab) setup
- `k8s/` – Bookinfo, monitoring, autoscaling, detector sidecar manifests
- `sidecar/proxy/` – detector proxy (Go)
- `loadgen/` – k6 traffic (legit users, attacks) – lab use only
- `experiments/` – one-command experiment runner + results
- `analysis/` – charts
- `app/` – TicketRush microservice app (in progress)

Quick start: `make lab`, then `make exp1` … `make exp4`. See `docs/`.

Lab use only: attack scripts must only target this local cluster.
