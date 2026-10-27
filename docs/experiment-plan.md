# Thesis Experiment Plan

Copy of the agreed plan (master copy: "ATH - Thesis" project). Last updated 2026-10-27.

## Thesis focus
Not AI model training. The goal is to observe how the Kubernetes HPA behaves under attack when traffic is filtered by a detector, compare approaches, and say which is better for real-world use. The AI model is one component of the experiment, not its subject.

## Order
1. **Phase 1: DDoS (HTTP flood)** — current phase.
2. **Phase 2: YoYo attack** — later. Reuses everything from Phase 1; only the attack pattern changes (on/off bursts).

## Environment
kind on a MacBook (Docker Desktop, ≥ 6 CPU / 10 GB). Cluster `thesis`: 1 control-plane + 4 workers labelled `testbed/role`: `app`, `legit-load`, `attack-load`, `monitoring`. k6 runs inside the cluster, so each group comes from its node's own pod range (no SNAT). Ranges are saved to `cluster/testbed-ips.env`. Limitation: all nodes share the Mac's CPU; final runs may be repeated on cloud VMs.

## Target application
Current: Istio Bookinfo (plain Kubernetes), `k8s/app/bookinfo/bookinfo-thesis.yaml`, namespace `bookinfo`.
- HPA and sidecar on **productpage** (entry point).
- Requests/limits on all Deployments; only reviews-v1 (no ratings); details and reviews fixed at 2 replicas.
Later: own application in `app/thesis-app/`, manifests in `k8s/app/thesis-app/`. Only `app/` and `k8s/app/` depend on the application.

## Filtering design (inside the target pod)
```
client ──► [ proxy sidecar ] ──► [ app ]
                 │   ▲
     counts each │   │ verdict per client IP
       request   │   │ (legit / attack)
                 ▼   │
          Prometheus  [ detector: oracle | noisy oracle | LUCID ]
                 │
     prometheus-adapter ──► HPA scales on legit_requests_per_second
```
Only the detector changes between runs; proxy, metrics and HPA stay the same.

## Detectors
- **Oracle**: labels by known attacker IP range. Perfect, lab-only upper bound.
- **Noisy oracle**: oracle with injected false-positive / false-negative rates (5%, 10%, 20%).
- **LUCID**: real CNN detector (doriguzzi/lucid-ddos). No shipped weights; train once on CSE-CIC-IDS2018 with default scripts. Run with `--predict_live` in the sidecar.

## Strategies compared
1. Default HPA on CPU (baseline).
2. Non-AI defense: ingress rate limiting per IP (+ longer scale-down window for YoYo).
3. HPA on filtered traffic with oracle / noisy oracle / LUCID.
(Optional: capping strategy — controller lowers maxReplicas on attack.)

## Scenarios
Normal load · legitimate flash crowd · constant HTTP flood · flood mixed with real users · (Phase 2) YoYo bursts.

## Metrics
Replica count over time · pod-hours (incl. wasted on attack) · p95 latency and error rate for legitimate users · scaling reaction time · oscillation count · sidecar CPU/memory overhead · detection delay.

## Phase 1 build order
1. Testbed basics — `make cluster` (kind, metrics-server, Prometheus/Grafana, Bookinfo, IP check).
2. Traffic generators — k6 users (normal, flash crowd) and attackers (HTTP flood).
3. Baseline runs — default CPU HPA under each scenario.
4. Oracle filtering — proxy sidecar + oracle + HPA on legit request rate (key milestone).
5. Noisy oracle — several error levels.
6. LUCID — train once, run live in sidecar.
7. Non-AI comparison — ingress rate limiting per IP.

## Research questions (draft)
1. How does the default HPA behave under HTTP flood and YoYo attacks (cost, service quality)?
2. How much does scaling on AI-filtered traffic improve on default HPA and non-AI defenses?
3. How does detection accuracy affect HPA behavior, and at what accuracy does AI filtering become worthwhile?
