# miam (dev-tools)

What to eat, at home or outside, for several households.
Source and docs: [platypod/miam](https://github.com/platypod/miam).

- **Image:** `ghcr.io/platypod/miam`, built when a `v*` tag is pushed. Image automation
  writes new versions to `dev`.
- **Enabled on prod only.** Local has no credentials for it.
- **Database:** its own `postgres:17` (`miam-db`) on a local volume, on the bare-metal
  node. The app runs on the same node.
- **Photos:** in `miam/` on the `apps` volume (NFS on prod).
- **Outside services:** places to eat come from an open OpenStreetMap export, downloaded
  weekly; addresses from `data.geopf.fr`; closures from
  `recherche-entreprises.api.gouv.fr`; map images are loaded by the browser from
  `tile.openstreetmap.org`. No key.
- **Auth:** two layers. Authelia lets in `miam_user` and `admins`; Miam then signs the
  person in through OIDC. To give someone access, add them to `miam_user` in LLDAP.
  They join a household with an invitation from inside the app.
  Exception: the vote page (`/vote`, `/api/vote/open`, `/api/vote/cast`, `/assets/`, `/icon.svg`)
  bypasses Authelia, so that guests can answer a vote link. The link opens that vote only.

## Credentials

In `platypod-sops`, under `miam`: `secretKey`, `database.ownerPassword`,
`database.appPassword`, `oidc.clientSecret.plain` and `.hashed`. The chart refuses to
render if one is missing.

The app connects as `miam_app`, which owns nothing, so that PostgreSQL enforces the
separation between households. `ownerPassword` is for migrations and backups. Both
passwords are set when the database is first created: changing them later also needs an
`ALTER ROLE`.

## Backup and restore

`miam-db-dump` writes a checked dump every night at 03:35 to `_db-backups/miam-logical/` on
the NFS `apps` share, readable by root only, kept 14 days. **Photos are not in it.** They are
plain files in `miam/photos/` on the same share: only a backup of the NAS itself saves both
from losing the NAS.

Restore tried on 2026-12-30: this dump into a throwaway pod gave the same content and
structure as the live database, and the app started on it.

**Never `pg_restore --clean` over the current database.** With a dump older than the last
upgrade, the newer tables stay and Miam no longer starts. Restore beside it, then swap:

```bash
alias kp='kubectl --context admin@platypod-prod -n prd-platypod'
# 1. A pod that sees the dumps (delete it at the end). Pick a file.
kp create job miam-restore --from=cronjob/miam-db-dump --dry-run=client -o json \
  | jq '.spec.template.spec.containers[0].command = ["sleep", "3600"]' | kp apply -f -
kp exec job/miam-restore -- ls -l /backup/_db-backups/miam-logical
# 2. Into a new database. If this fails, nothing has changed.
kp exec job/miam-restore -- bash -c 'set -e; export PGUSER=$POSTGRES_USER PGPASSWORD=$POSTGRES_PASSWORD
  createdb -T template0 miam_restored
  pg_restore --exit-on-error --single-transaction --no-owner -d miam_restored \
    /backup/_db-backups/miam-logical/FILE.dump
  psql -d miam_restored -c "DELETE FROM session"'
# 3. Swap. Flux may start the app again at its next run: do this in one go.
kp scale deploy/miam --replicas=0
kp exec deploy/miam-db -- psql -U miam -d postgres -v ON_ERROR_STOP=1 \
  -c 'ALTER DATABASE miam RENAME TO miam_before' -c 'ALTER DATABASE miam_restored RENAME TO miam'
kp scale deploy/miam --replicas=1
kp delete job miam-restore
```

Everyone signs in again. Once checked: `dropdb -U miam miam_before` in the database pod.
The `miam_app` role is not in the dump; on a new volume the init script creates it.
