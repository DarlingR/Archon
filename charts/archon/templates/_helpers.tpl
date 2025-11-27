{{- define "archon.name" -}}
{{- default .Chart.Name .Values.global.nameOverride | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "archon.fullname" -}}
{{- if .Values.global.fullnameOverride -}}
{{- .Values.global.fullnameOverride | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- $name := default .Chart.Name .Values.global.nameOverride -}}
{{- if contains $name .Release.Name -}}
{{- .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{- define "archon.componentName" -}}
{{- printf "%s-%s" (include "archon.fullname" .root) .name | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "archon.labels" -}}
helm.sh/chart: {{ .Chart.Name }}-{{ .Chart.Version | replace "+" "_" }}
app.kubernetes.io/name: {{ include "archon.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end -}}

{{- define "archon.selectorLabels" -}}
app.kubernetes.io/name: {{ include "archon.name" .root }}
app.kubernetes.io/instance: {{ .root.Release.Name }}
app.kubernetes.io/component: {{ .name }}
{{- end -}}

{{- define "archon.image" -}}
{{- $registry := .root.Values.global.imageRegistry -}}
{{- $repo := .image.repository -}}
{{- $tag := default .root.Chart.AppVersion .image.tag -}}
{{- if $registry -}}
{{- printf "%s/%s:%s" $registry $repo $tag -}}
{{- else -}}
{{- printf "%s:%s" $repo $tag -}}
{{- end -}}
{{- end -}}

{{- define "archon.supabaseServiceKeyEnv" -}}
{{- $supabase := .Values.global.supabase -}}
{{- $secretName := default (printf "%s-supabase" (include "archon.fullname" .)) $supabase.existingSecret -}}
{{- if or $supabase.serviceKey $supabase.existingSecret -}}
- name: SUPABASE_SERVICE_KEY
  valueFrom:
    secretKeyRef:
      name: {{ $secretName }}
      key: {{ default "SUPABASE_SERVICE_KEY" $supabase.existingSecretKey }}
{{- else -}}
{{- fail "global.supabase.serviceKey or global.supabase.existingSecret is required" -}}
{{- end -}}
{{- end -}}

{{- define "archon.serviceAccountName" -}}
{{- if .Values.global.serviceAccount.create -}}
{{ default (include "archon.fullname" .) .Values.global.serviceAccount.name }}
{{- else -}}
{{- default "default" .Values.global.serviceAccount.name -}}
{{- end -}}
{{- end -}}
