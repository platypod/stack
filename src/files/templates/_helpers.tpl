

{{/*
Scheduling helpers for workloads that belong on the bare-metal control plane
(chuwi-cp1, label node.platypod/platform=baremetal, tainted
platypod.io/reserved=primary:NoSchedule). Include both in the pod spec, right
after the matching toleration:

  {{- include "files.baremetalAffinity" . | nindent 6 }}
  {{- include "files.baremetalPin" . | nindent 6 }}

baremetalAffinity: always a *preferred* affinity (weight 100) so local, which
has no such label, still schedules. The descheduler (infrastructure/descheduler,
prod only) moves a pod back once the node is Ready again.

baremetalPin: a hard nodeSelector, emitted only when traefik.externalIP is set
(prod only: it is the prod-vs-local discriminator, see CLAUDE.md "prod has no
MetalLB"). Use it for OOM-prone workloads whose usage exceeds what the memory-
starved vfkit workers can give: during a control-plane reboot they then stay
Pending instead of crash-looping (exit 137) on a worker.
*/}}
{{- define "files.baremetalAffinity" -}}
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

{{- define "files.baremetalPin" -}}
{{- if .Values.traefik.externalIP }}
nodeSelector:
  node.platypod/platform: baremetal
{{- end }}
{{- end -}}
