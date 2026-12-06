{{/*
Whether at least one Minecraft instance is enabled. mc-router (Deployment,
Service, RBAC) only needs to exist when there's something for it to route to —
this keeps "enable an instance" the only knob, instead of a second toggle that
can drift out of sync with the instances map.

Call with the root context, e.g.:
  {{- if eq (include "games.minecraft.anyEnabled" .) "true" }}
*/}}
{{- define "games.minecraft.anyEnabled" -}}
{{- $anyEnabled := false -}}
{{- range $name, $instance := .Values.minecraft.instances -}}
{{- if $instance.enable -}}
{{- $anyEnabled = true -}}
{{- end -}}
{{- end -}}
{{- $anyEnabled -}}
{{- end -}}

{{/*
Placement for games that must live on the bare-metal node (chuwi-cp1, label
node.platypod/platform=baremetal, tainted platypod.io/reserved=primary:NoSchedule).
The workers (mini1-w2 ~4Gi, mini4-w1 ~10Gi) are kept for observability and
small services, so every game is pinned off them.
  games.primaryToleration: tolerate the primary taint (harmless on local).
  games.baremetalPin:      hard nodeSelector, only when traefik.externalIP is
                           set (prod-only discriminator, see CLAUDE.md), so
                           local — which has no such label — still schedules.
Include both right after the pod spec's `spec:`:
  {{- include "games.primaryToleration" . | nindent 6 }}
  {{- include "games.baremetalPin" . | nindent 6 }}
*/}}
{{- define "games.primaryToleration" -}}
tolerations:
- key: platypod.io/reserved
  operator: Equal
  value: primary
  effect: NoSchedule
{{- end -}}

{{- define "games.baremetalPin" -}}
{{- if .Values.traefik.externalIP }}
nodeSelector:
  node.platypod/platform: baremetal
{{- end }}
{{- end -}}
