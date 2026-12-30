# homepage (core)

gethomepage/homepage — the landing dashboard at the apex domain
(`homepage.<domain>`), linking out to every service with status widgets.

- **Image:** `homepage.image` (pinned).
- **Port:** `3000`.
- **Config:** services/groups/widgets are rendered from a ConfigMap
  (`homepage--config-map.yaml`); the pod carries a `checksum/config` annotation so
  it restarts when that config changes.

Mostly default upstream behaviour — the substance is the service catalog in the
ConfigMap. Note: widget API keys (e.g. for the *arr apps) reference the same secrets
the apps use; keep them in sync when rotating.

## Adding your own tiles

`homepage.extraServices` appends tiles to an existing category (`Media-User`,
`Infrastructure`, `Dev Tools`, `Games`, `Media-Maintainer`) without editing the
template; any other name creates a new category. Set it per environment in
`platypod-sops`. Example in `apps/base/values/core.yaml`.
