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
- **Alerts:** with `uptimeKuma.telegram.botToken` and `chatId` set (in `platypod-sops`), the
  job creates a Telegram notification and links it to the monitors that have `notify: true`.
  Emptying either value removes it. Notifications linked by hand in the UI are kept.
- **Machines:** `type: ping` (`host`) and `type: port` (`host`, `port`) monitors watch hosts and
  nodes. With `retries: 4` a message goes out after about 5 minutes down.
  Uptime-Kuma never retries a message that failed to send, so give these a `resend` too
  (`resend: 360` repeats it every 6 hours while down). Uptime-Kuma runs on
  one node: if that node, the power or the internet goes, nothing is sent.
- Seeded service monitors are **in-cluster (ClusterIP)** checks so they measure real app health,
  not Authelia's login redirect.
