{{/*
Comma-separated list of LLDAP group names that grant the Grafana dashboard
scope-shim's admin scope (see grafana_scope-shim/config-map.yaml's ADMIN_GROUPS
env var and docs/observability/dashboard-multitenancy.md): grafana's own
"_admin" group, every category it belongs to that actually has an admin tier,
and the global "admins" superuser.

Source of truth is apps/base/values/security.yaml's security.accessGroups, read directly
here rather than via the security chart's equivalent helpers
(security.toolSubjects et al) — Helm named templates aren't visible across
separate top-level charts, and this chart only ever needs it for one tool, so
duplicating the ~10 lines beats a cross-chart coupling. If grafana's entry
there ever changes shape (a new category, roles renamed), update this
alongside it.

Call with the root context: {{ include "observability.grafanaAdminGroups" . }}
*/}}
{{- define "observability.grafanaAdminGroups" -}}
{{- $cfg := .Values.security.accessGroups.grafana -}}
{{- $groups := list -}}
{{- if has "admin" $cfg.roles -}}
{{- $groups = append $groups "grafana_admin" -}}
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
GROUP_OWNERS for the scope shim: "lldap_group=owner,..." from observability.scopeShim.groupOwners
(map of LLDAP group -> extra `owner` value its members may read).
*/}}
{{- define "observability.groupOwners" -}}
{{- $pairs := list -}}
{{- range $group, $owner := .Values.observability.scopeShim.groupOwners -}}
{{- $pairs = append $pairs (printf "%s=%s" $group $owner) -}}
{{- end -}}
{{- join "," (sortAlpha $pairs) -}}
{{- end -}}

{{/*
Scheduling helpers for workloads that belong on the bare-metal control plane
(chuwi-cp1, label node.platypod/platform=baremetal, tainted
platypod.io/reserved=primary:NoSchedule). Include both in the pod spec, right
after the matching toleration:

  {{- include "observability.baremetalAffinity" . | nindent 6 }}
  {{- include "observability.baremetalPin" . | nindent 6 }}

baremetalAffinity: always a *preferred* affinity (weight 100) so local, which
has no such label, still schedules. The descheduler (infrastructure/descheduler,
prod only) moves a pod back once the node is Ready again.

baremetalPin: a hard nodeSelector, emitted only when traefik.externalIP is set
(prod only: it is the prod-vs-local discriminator, see CLAUDE.md "prod has no
MetalLB"). Use it for OOM-prone workloads whose usage exceeds what the memory-
starved vfkit workers can give: during a control-plane reboot they then stay
Pending instead of crash-looping (exit 137) on a worker.
*/}}
{{- define "observability.baremetalAffinity" -}}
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

{{- define "observability.baremetalPin" -}}
{{- if .Values.traefik.externalIP }}
nodeSelector:
  node.platypod/platform: baremetal
{{- end }}
{{- end -}}

{{/*
Observability lives on the one worker named by observability.preferredNode
(mini1-w2 in prod; unset/unmatched on local, where it is a no-op). Emitted as a
*preferred* node-affinity term (weight 100) so a rollout can still surge onto
another worker when that node is full. Include inside an existing
`preferredDuringSchedulingIgnoredDuringExecution:` list:
  {{- include "observability.preferredNodeTerm" $ | nindent 10 }}
*/}}
{{- define "observability.preferredNodeTerm" -}}
{{- with .Values.observability.preferredNode }}
- weight: 100
  preference:
    matchExpressions:
    - key: kubernetes.io/hostname
      operator: In
      values: [{{ . | quote }}]
{{- end }}
{{- end -}}

{{/*
Toleration for the observability-only taint on the mini1 worker
(platypod.io/reserved=observability:NoSchedule, set in prod's node_taints).
mini1-w2 is reserved for the observability stack; only pods carrying this
toleration may schedule there. Harmless where the taint doesn't exist (local).
*/}}
{{- define "observability.reservedToleration" -}}
tolerations:
- key: platypod.io/reserved
  operator: Equal
  value: observability
  effect: NoSchedule
{{- end }}

{{/* Non-empty when the Telegram bot is configured; its Secret comes with Uptime-Kuma. */}}
{{- define "observability.telegramAlerts" -}}
{{- if and .Values.uptimeKuma.enable .Values.uptimeKuma.telegram.botToken .Values.uptimeKuma.telegram.chatId }}true{{ end }}
{{- end }}

{{/*
One Grafana alert rule: run `expr`, compare each result with `value`.
noData / error: state when the query finds nothing / fails (default: unchanged).
Grafana expands $VAR in contact points, but not in queries or annotations.
*/}}
{{- define "observability.alertRule" -}}
- uid: {{ .uid }}
  title: {{ .title }}
  condition: B
  for: {{ .for }}
  noDataState: {{ .noData | default "KeepLast" }}
  execErrState: {{ .error | default "KeepLast" }}
  annotations:
    summary: {{ .summary | quote }}
    {{- with .resolved }}
    resolved: {{ . | quote }}
    {{- end }}
  notification_settings:
    receiver: {{ .receiver | default "Telegram" }}
    group_wait: 30s
    group_interval: 5m
    repeat_interval: 24h
  data:
  - refId: A
    datasourceUid: metrics
    relativeTimeRange: { from: 600, to: 0 }
    model:
      refId: A
      instant: true
      range: false
      expr: {{ .expr | quote }}
  - refId: B
    datasourceUid: __expr__
    model:
      refId: B
      type: threshold
      expression: A
      conditions:
      - evaluator: { type: {{ .op }}, params: [{{ .value }}] }
{{- end }}
