{{/*
Miam runs next to its database, whose local volume is on the bare-metal node.
Same placement as games.primaryToleration + games.baremetalPin: the pin applies
only when traefik.externalIP is set (prod), since local has no such label.
*/}}
{{- define "miam.placement" -}}
tolerations:
- key: platypod.io/reserved
  operator: Equal
  value: primary
  effect: NoSchedule
{{- if .Values.traefik.externalIP }}
nodeSelector:
  node.platypod/platform: baremetal
{{- end }}
{{- end -}}
