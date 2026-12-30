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

`miam-db-dump` writes a checked dump every night at 03:35 to
`_db-backups/miam-logical/` on the NFS `apps` share, kept 14 days. To restore, stop the
app, then as the owner role run `pg_restore --clean --if-exists --no-owner -d miam <file>`.
Photos are not in the dump. They are plain files in `miam/photos/` on the same share, so
that share's own backup covers them, or nothing does.
The `miam_app` role is not in the dump; the init script creates it on a new database.
