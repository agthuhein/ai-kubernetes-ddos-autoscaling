# ATH Thesis: DDoS-aware autoscaling on Kubernetes

How does the Kubernetes Horizontal Pod Autoscaler (HPA) behave under attack,
and does scaling on detector-filtered traffic (oracle, noisy oracle, LUCID)
work better than default scaling or simple non-AI defenses?

The full plan is in [docs/experiment-plan.md](docs/experiment-plan.md).

## Prerequisites (macOS)

| Tool | Install | Notes |
|---|---|---|
| Docker Desktop | https://www.docker.com/products/docker-desktop/ | Settings → Resources: **≥ 6 CPUs, ≥ 10 GB memory** |
| kind ≥ 0.27 | `brew install kind` | Kubernetes in Docker |
| kubectl | `brew install kubectl` | |
| helm | `brew install helm` | |
| k6 (optional, local) | `brew install k6` | k6 also runs inside the cluster |

## Quick start

```bash
make cluster     # Step 1: create cluster, monitoring, Bookinfo, then verify
make verify      # re-run the client-IP and HTTP checks only
make grafana     # http://localhost:3000  (prints the login)
make prometheus  # http://localhost:9090
make app         # http://localhost:9080/productpage
make teardown    # delete the cluster
```

## Testbed layout

| kind node | Label `testbed/role` | Runs |
|---|---|---|
| thesis-control-plane | – | Kubernetes control plane |
| thesis-worker | `app` | Application under test (Bookinfo now) |
| thesis-worker2 | `legit-load` | k6 legitimate users |
| thesis-worker3 | `attack-load` | k6 attackers (**lab only**) |
| thesis-worker4 | `monitoring` | Prometheus, Grafana, metrics-server |

Each node has its own pod IP range, so the application can tell legitimate
users from attackers by source IP. `cluster/testbed-ips.env` records the ranges.

> Attack traffic is generated **only inside this local lab cluster**, against
> an application you own. Never point the attack scripts at other systems.

## Folder overview

| Folder | Contents |
|---|---|
| `cluster/` | kind config, setup / verify / teardown scripts |
| `app/` | Source of the own thesis application (later) |
| `k8s/` | All Kubernetes manifests and Helm values |
| `sidecar/` | Proxy sidecar and detectors (oracle, noisy oracle, LUCID) |
| `models/` | LUCID training scripts; trained models are not in git |
| `loadgen/` | k6 scripts for users and attackers |
| `experiments/` | Scenario definitions, run script, raw results |
| `analysis/` | Metric collection and plots for the thesis |
| `docs/` | Plan and architecture diagrams |

## Status

- [ ] Step 1 – Testbed basics
- [ ] Step 2 – Traffic generators
- [ ] Step 3 – Baseline runs (CPU HPA)
- [ ] Step 4 – Oracle filtering
- [ ] Step 5 – Noisy oracle
- [ ] Step 6 – LUCID
- [ ] Step 7 – Non-AI comparison (rate limiting)
