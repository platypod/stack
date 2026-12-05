# suwayomi (media)

Manga server (Tachiyomi-compatible).

- **Image:** `ghcr.io/suwayomi/suwayomi-server:v2.4.2366` (pinned).
- **Storage:** library on NFS `media`; config on the local `config` volume.
- **Setup:** [suwayomi-setup](suwayomi-setup-job.md).

## Operational notes

- **Database:** H2 (`database.mv.db`) on the NFS `apps` volume. H2's MVStore does
  not recover from a mid-run I/O error: after an NFS `Input/output error` every
  query fails until the JVM restarts, even though the file is intact. Restart the
  pod (`kubectl -n prd-platypod rollout restart deploy/suwayomi`). Nightly
  `.tachibk` backups are in `backups/` next to the DB, restorable from the UI.
- **Init chown:** `init-permissions` only runs `chown -R` on the data dir when it
  is not already owned by uid 1000 (first mount). A recursive chown on every
  start hung for 12+ minutes on 2026-12-05 during an NFS stall.
