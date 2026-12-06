# jellyfin (media)

The media server.

- **Image:** `jellyfin.image` (pinned, e.g. `10.11.11`).
- **Storage:** library read-only on NFS `media` (`jellyfin.pvc.media`, mounted
  at `/media`); config on `jellyfin.pvc.config`.
- **Metrics:** scraped via the json-exporter `jellyfin` module (playback) and/or the
  native Prometheus endpoint — both optional, gated in the collector values.
- **Setup:** [jellyfin-setup](jellyfin-setup-job.md) seeds initial config.
- **LDAP auth + Moonfin plugin + library seeding:** see
  [jellyfin-ldap.md](jellyfin-ldap.md) — automated in dev, manual on prod
  (host-native, outside this repo).

## Streaming path and tuning (prod)

Prod's Jellyfin is host-native on mini4 (`Jellyfin.app`, VideoToolbox), proxied
by Traefik on chuwi-cp1 (`jellyfin.proxy.*`). Measured 2026-12-06: the Traefik
hop, the LAN (0.4 ms) and mini4's NFS mount (~100 MB/s) are not bottlenecks.

- **Mid-stream buffering at Traefik restarts:** Traefik now drains
  (`traefik.drain.*`, 30 min) so streams already open finish on the old pod
  during a rollout. `replicasNb` stays 1: the wildcard cert is one `acme.json`,
  which Traefik cannot share across instances.
- **Transcoding:** throttling and segment deletion are enabled in Jellyfin's
  encoding settings (host-side, not in this repo — Dashboard → Playback →
  Transcoding, or `POST /System/Configuration/encoding`).
- **Known noise:** `database is locked` / `unable to delete/modify
  user-function` errors on `/Items` around the 6-hourly "Optimize database"
  task and Moonfin tasks. Affects browsing, not data transfer.
- **Other buffering causes to rule out:** NAS stalls (mini4's NFS mount is
  `hard`, so an NAS hiccup freezes reads), client Wi-Fi, WAN upload for
  remote viewers.
