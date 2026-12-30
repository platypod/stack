# Grafana alerts (observability)

Uptime-Kuma says when something **is down**; these rules say when something **is going
wrong**. Both use the Telegram bot set in `uptimeKuma.telegram` (`platypod-sops`).

- **Template:** `src/observability/templates/observability/grafana/alerting-config-map.yaml`
  (rule shape: `observability.alertRule` in `src/observability/templates/_helpers.tpl`).
- **Settings:** `observability.dashboard.alerting` (`diskFullPercent`, `certificateDays`).

| Rule | Fires when |
|---|---|
| Scheduled job failed | a CronJob run gave up after its retries. One message per run, no recovery message |
| Node disk filling up | a node's disk is above `diskFullPercent` for 15 min |
| Certificate not renewed | under `certificateDays` left (Traefik renews 30 days before) |
| Metrics missing | nothing arrives, or Mimir can't be read, for 15 min |
| NAS problem | a disk, RAID, power, fan or system status is failed or degraded |
| NAS not reporting | the NAS is silent while other metrics still arrive |
| NAS filling up | a volume is above `diskFullPercent` for 15 min |

The NAS rules need the `synologySnmp` receiver. Firing alerts repeat every 24 h.

## Gotchas
- **An error in this file stops Grafana from starting.** Start the pinned image with the
  rendered file before shipping a change.
- Grafana expands `$VAR` in contact points, not in queries or annotations. An expanded
  number becomes a number, which `chatid` refuses: hence the literal chat id.
- Provisioned rules stay in Grafana's database when they leave the file. Without a bot, the
  file lists them under `deleteRules` instead. To drop one rule, move its uid there.
- Rules name their contact point, so the notification policies are not touched.
- Rules run without a user. The scope shim lets them read `_shared` and `_admin` series
  only, see [dashboard-multitenancy](dashboard-multitenancy.md).
- **Failed jobs** stay listed for weeks, so a run counts only if it was not there 24 h ago.
  That needs 24 h of history: the rule is silent on the first day. A run that never started
  is not detected.
- Without data, rules keep their last state. If Grafana itself is down nothing is sent;
  Uptime-Kuma watches Grafana and Mimir for that.
