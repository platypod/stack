# uptime-kuma-setup (Job)

Post-install/upgrade hook that creates the Uptime-Kuma admin and seeds the monitors
declared in `uptimeKuma.monitors`, plus `uptimeKuma.extraMonitors` (same format, for
services outside this repo; set it in `platypod-sops`).

- **Template:** `src/observability/templates/observability/uptime-kuma/uptime-kuma--setup-job.yaml`
- **Idempotent:** monitors matched by name; add entries in values to create them. To delete one,
  set its `enable` to false for one deploy, then drop the entry: a monitor whose entry
  is simply removed stays in Uptime-Kuma.
- **Uses the Socket.io seed API** — which is why Uptime-Kuma is pinned to **1.23.x**
  (2.x removed it). See [uptime-kuma](uptime-kuma.md).
- Seeded monitors are **in-cluster (ClusterIP)** checks so they measure real app health,
  not Authelia's login redirect.
