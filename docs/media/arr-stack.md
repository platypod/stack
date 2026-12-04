# *arr stack (media): sonarr / radarr / prowlarr / readarr / bazarr / flaresolverr / shelfmark

The acquisition apps. Grouped here — they share the same pattern.

- **Images:** LinuxServer `:latest` (**unpinned**) for sonarr/radarr/prowlarr/bazarr;
  **readarr is replaced by `ghcr.io/pennydreadful/bookshelf:hardcover-v0.4.20.129`**
  (a maintained fork — upstream Readarr is end-of-life). flaresolverr is
  `flaresolverr/flaresolverr:latest`.

## readarr/bookshelf → shelfmark migration (2026-09)

Bookshelf's metadata comes from `rreading-glasses`, routed through a shared
public proxy (`hardcover.bookinfo.pro`). That proxy has been intermittently
broken since January 2026 for the whole community — see
[pennydreadful/bookshelf#102](https://github.com/pennydreadful/bookshelf/discussions/102)
— and bookshelf itself hasn't been pushed to since 2026-02-04, so fixes for
this aren't coming from upstream. **Readarr is retired**: `readarr.enable`
defaults to `false` in `registry.yaml` (kept enable-able for a quick rollback
comparison, not removed outright). `shelfmark` replaces it — `enable: false`
by default in `registry.yaml`, opted in per-env via `platypod-sops`
(`true` on both `local` and `prd` as of the 2026-09 cutover).

- Different paradigm: **on-demand search/request tool**, not an
  author-monitor. No `apiKey`-gated homepage widget the way the *arrs have
  one — configured entirely via env vars, no seeded config file.
- Metadata comes from **Hardcover's official API directly**, using a
  personal token (`shelfmark.hardcover.apiKey`) — not the shared proxy. Get
  one free at hardcover.app/account/api (starts with `hc_pat_`); real value
  lives in `platypod-sops`, never in this repo's defaults.
- Image pinned to `ghcr.io/calibrain/shelfmark:v1.3.13` (unlike the rest of
  this module, which stays on unpinned LinuxServer `:latest` tags).
- Mounts the full `media` share at `{{ .Values.media.system.data.path }}`
  (same as readarr) plus a `/books` mount (subPath `books`) matching
  Shelfmark's own documented default volume layout.
- **Wired to Prowlarr and all three torrent clients**, each independently
  gated behind that service's own `.enable` flag so nothing breaks when one
  is off (only Transmission is actually on in either environment today;
  qBittorrent/Deluge are scaffolded and will pick up automatically the day
  either gets enabled — no template change needed):
  - `PROWLARR_ENABLED`/`PROWLARR_URL`/`PROWLARR_API_KEY` — only when
    `prowlarr.enable`.
  - `PROWLARR_TORRENT_CLIENT` picks the active client itself, preferring
    Transmission > qBittorrent > Deluge (whichever is enabled).
  - `TRANSMISSION_*` / `QBITTORRENT_*` / `DELUGE_*` connection + credential
    env vars, each behind its own service's `.enable` flag.
  - `ONBOARDING=false` — everything above is env-driven config, so
    Shelfmark's first-run setup wizard has nothing left to do. Confirmed
    against its own source (`shelfmark/core/onboarding.py`): unset,
    `is_onboarding_complete()` reads a flag from `settings.json`; set to
    `false`, it short-circuits to "already done" instead.
  - **Usenet**: `PROWLARR_USENET_CLIENT=sabnzbd` + `SABNZBD_URL`/`SABNZBD_API_KEY`,
    gated on `sabnzbd.enable`. Shelfmark doesn't need its own Newznab
    connection for this — it searches through Prowlarr's indexers directly,
    and althub.co.za (the Newznab indexer already in this stack) is wired
    into **Prowlarr itself** by the existing `sabnzbd-setup` Job
    (`prowlarr.indexers.althub.apiKey` in `media.yaml`/`platypod-sops`), not
    Shelfmark. On `local` that key is unset (althub inactive there) and
    SABnzbd has no usenet provider configured either — both pre-existing
    gaps, same "needs the user's own account" shape as the Hardcover token,
    unrelated to Shelfmark's own wiring. `prd` already has both.
  - **Torrents (yggreborn)**: a Generic Torznab indexer wired into Prowlarr by
    the same `sabnzbd-setup` Job (`prowlarr.indexers.yggreborn.*`; passkey in
    `platypod-sops`, prd only). Base URL is `api.yggreborn.org` (`www` 302s to
    it). Prowlarr caps one unit per indexer, so limits are hourly:
    200 queries/h and 12 grabs/h, chosen to stay under the tracker's
    600/h, 5000/day searches and 90/h, 300/day downloads even sustained. Its
    per-minute caps (30 / 10) can't be enforced. No `flaresolverr` tag: the API
    host answered plain 200s with no Cloudflare challenge; add the tag (as
    althub has) only if real searches start returning 403/1010.
- **Auth:** all are on the Authelia **`bypass`** list — they expose their own API/auth
  and forward-auth would break inter-app API calls (Prowlarr→*arr, Bazarr→*arr,
  Jellyseerr→*arr). See [authelia](../security/authelia.md).
- **Storage:** config dirs on the local `config` volume (SQLite); library/downloads on
  the NFS `media` share.
- **Ports:** standard (sonarr 8989, radarr 7878, prowlarr 9696, bazarr 6767,
  flaresolverr 8191) — each with a host via Traefik.

**Maintenance note:** these `:latest` tags are the main deviation from the
pin-everything convention.

## althub rate limiting (2026-09-02/03)

`althub` went into an escalating "Indexer is disabled till..." cycle in
Prowlarr for over a day, initially misdiagnosed as a Cloudflare bot-fingerprint
block (a real `403 error 1010` was seen on one raw request) needing a
FlareSolverr fix. That fix (routing `althub` through FlareSolverr by tag —
already registered as a Prowlarr indexer proxy, see
`flaresolverr--deployment.yaml`) is real and worth keeping, but turned out not
to be the actual cause: the failing requests were plain `429 Too Many
Requests` from althub's own server, not a Cloudflare JS-challenge (the only
thing FlareSolverr can solve) — confirmed by Prowlarr's logs never mentioning
FlareSolverr for those requests at all.

The real cause, found by reading althub's own published policy
(`help.althub.co.za/using-althub/abusing-the-api`): they rate-limit and
IP-ban based on **request frequency**, and ask clients to self-limit to
roughly **one request per 10 minutes, minimum**. Repeated rapid manual testing
while diagnosing the (wrong) Cloudflare theory violated that badly and is the
far more likely actual cause of the escalating ban — Prowlarr's own failure
timestamps for this indexer predate any of this session's testing, so it
wasn't purely self-inflicted, but the testing made it measurably worse each
time (confirmed live: one clean attempt after manually clearing Prowlarr's
`IndexerStatus` row in Postgres immediately re-triggered a fresh ban).

Prowlarr has no per-request spacing throttle — only a per-period **count**
cap (`baseSettings.queryLimit` + `baseSettings.limitsUnit`, in its indexer
schema, unset/unlimited by default). `prowlarr.indexers.althub.queryLimit`
(default `6`, unit fixed to Hour in the Job) is the closest real enforcement
available of althub's stated policy — not a perfect match for "10 minutes
apart" but a hard ceiling on burst volume. Set via `platypod-sops` per-env
like the API key; the `sabnzbd-setup` Job applies it with `forceSave=true`
(a normal save re-validates the connection first, which is exactly the
request that gets rate-limited — without `forceSave`, an upsert attempted
during one of althub's bad spells fails outright and neither this nor the
FlareSolverr tag ever gets applied).

**If this happens again:** don't repeatedly retest by hand. Clearing
Prowlarr's `IndexerStatus` row (`DELETE FROM "IndexerStatus" WHERE
"ProviderId" = <id>;` in the `prowlarrMain` schema on the shared `transverse-db`
Postgres instance) resets the backoff for exactly one clean attempt — useful
for a single deliberate test, not for repeated probing.
