# Roadmap & tech stack (decided 6 Nov 2026)

## Tech stack

| Area         | Now (local)                                                                                | Later                                                                                                                                            |
| ------------ | ------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------ |
| Cluster      | kind on MacBook (`ai-ddos-lab`)                                                            | Google GKE or AWS EKS                                                                                                                            |
| Provisioning | Makefile + shell scripts (`make lab`)                                                      | **Terraform** (cluster, node pools, monitoring, app, registry)                                                                                   |
| Monitoring   | kube-prometheus-stack (Prometheus, Grafana), metrics-server, Prometheus Adapter (Helm)     | same Helm charts, installed by Terraform helm provider                                                                                           |
| App          | Bookinfo + TicketRush: Java 21 / Spring Boot, Node.js, React, Nginx gateway, DB (see note) | same                                                                                                                                             |
| Images       | built locally, `kind load docker-image`                                                    | container registry (GHCR / Artifact Registry / ECR)                                                                                              |
| Load         | k6 Jobs inside the cluster                                                                 | same, inside the cluster/VPC                                                                                                                     |
| Results      | runner → CSV/JSON + per-run chart                                                          | comparison charts: **line** (pods/latency over time), **bar** (cost, P50/P95/P99, errors), **pie** (traffic share legit/attack/blocked) + tables |

Database: spec says **MySQL 8.4**; user wrote "mssql" on 6 Nov — to confirm (MySQL vs Microsoft SQL Server).

## Design rules so the move to Terraform + cloud is easy

1. **Plain Kubernetes YAML / Helm values**, no kind-only tricks inside app manifests → Terraform `kubernetes`/`helm` providers can apply the same files.
2. **Environment-specific values in one place** (node labels, image registry/tag, replica limits, resource sizes) → later Kustomize overlays or Terraform variables: `local`, `gke`, `eks`.
3. **Images referenced by registry + tag** (`<registry>/ticketrush/<svc>:<tag>`); local default = kind-loaded image.
4. **Node roles via labels** (`testbed/role=app|legit-load|attack-load|monitoring`) → become separate node pools in the cloud.
5. **No secrets in Git**: Kubernetes Secrets created by scripts/Terraform from variables; `.env` ignored.
6. Experiment runner talks only to `kubectl` + Prometheus API → works unchanged on any cluster.

Planned layout:

```
infra/terraform/
  modules/ (cluster, monitoring, app, registry)
  envs/local (kind provider) | envs/gke | envs/eks
```

## Cloud phase — things to check before running attacks there

- **Provider policy:** load tests against your own resources are generally allowed, but **DDoS simulation** has special rules (e.g. AWS requires DDoS simulation tests to go through its pre-approved testing partners; Google requires compliance with its Acceptable Use Policy). Read the current policy before any attack run and keep all attack traffic **inside the same cluster/VPC**, never through public endpoints.
- **Budget:** set billing alerts/budgets; tear down after each session (`terraform destroy`).
- **New measurement:** real money — node-hours × price; interaction of HPA with the Cluster Autoscaler (new nodes).
