{{/*
TCP startup + liveness probes for the *arr apps (sonarr/radarr/prowlarr/readarr/
bazarr). These LinuxServer images keep the container alive even when the .NET app
fails to start (it parks at "waiting for user intervention"), so without a probe a
dead app stays Running and the ingress returns 502. The kubelet can't see the
ingress 502 — the pod-level equivalent is "the port refuses connections", which a
TCP-socket probe detects. We avoid an HTTP /ping probe because that endpoint
returns 500 while the DB is still migrating on a cold start.

Call with the container port as the context, e.g.:
  {{- include "media.netProbes" .Values.sonarr.ports.http.targetPort | nindent 8 }}

The startupProbe gives the app up to 5 min (30 × 10s) to bind its port — covering
slow DB migrations — before the livenessProbe takes over and restarts a hung app.
*/}}
{{- define "media.netProbes" -}}
startupProbe:
  tcpSocket:
    port: {{ . }}
  periodSeconds: 10
  failureThreshold: 30
livenessProbe:
  tcpSocket:
    port: {{ . }}
  periodSeconds: 20
  timeoutSeconds: 5
  failureThreshold: 3
{{- end -}}

{{/*
Comma-separated list of LLDAP group names that grant Mediarvester's in-app
admin role (mediarvester/src/api/deps.py's ADMIN_GROUPS env var): the tool's
own "_admin" group, every category it belongs to that actually has an admin
tier, and the global "admins" superuser.

Source of truth is apps/base/values/security.yaml's security.accessGroups, read directly
here rather than via the security chart's equivalent helpers
(security.toolSubjects et al) — Helm named templates aren't visible across
separate top-level charts, and this chart only ever needs it for one tool, so
duplicating the ~10 lines beats a cross-chart coupling. If mediarvester's
entry there ever changes shape (a new category, roles renamed), update this
alongside it.

Call with the root context: {{ include "media.mediarvesterAdminGroups" . }}
*/}}
{{- define "media.mediarvesterAdminGroups" -}}
{{- $cfg := .Values.security.accessGroups.mediarvester -}}
{{- $groups := list -}}
{{- if has "admin" $cfg.roles -}}
{{- $groups = append $groups "mediarvester_admin" -}}
{{- end -}}
{{- range $cat := $cfg.categories -}}
{{- $catCfg := index $.Values.security.categories $cat -}}
{{- if $catCfg.admin -}}
{{- $groups = append $groups (printf "%s_admin" $cat) -}}
{{- end -}}
{{- end -}}
{{- $groups = append $groups "admins" -}}
{{- join "," $groups -}}
{{- end -}}

{{/*
Scheduling helpers for workloads that belong on the bare-metal control plane
(chuwi-cp1, label node.platypod/platform=baremetal, tainted
platypod.io/reserved=primary:NoSchedule). Include both in the pod spec, right
after the matching toleration:

  {{- include "media.baremetalAffinity" . | nindent 6 }}
  {{- include "media.baremetalPin" . | nindent 6 }}

baremetalAffinity: always a *preferred* affinity (weight 100) so local, which
has no such label, still schedules. The descheduler (infrastructure/descheduler,
prod only) moves a pod back once the node is Ready again.

baremetalPin: a hard nodeSelector, emitted only when traefik.externalIP is set
(prod only: it is the prod-vs-local discriminator, see CLAUDE.md "prod has no
MetalLB"). Use it for OOM-prone workloads whose usage exceeds what the memory-
starved vfkit workers can give: during a control-plane reboot they then stay
Pending instead of crash-looping (exit 137) on a worker.
*/}}
{{- define "media.baremetalAffinity" -}}
affinity:
  nodeAffinity:
    preferredDuringSchedulingIgnoredDuringExecution:
    - weight: 100
      preference:
        matchExpressions:
        - key: node.platypod/platform
          operator: In
          values: ["baremetal"]
{{- end -}}

{{- define "media.baremetalPin" -}}
{{- if .Values.traefik.externalIP }}
nodeSelector:
  node.platypod/platform: baremetal
{{- end }}
{{- end -}}
