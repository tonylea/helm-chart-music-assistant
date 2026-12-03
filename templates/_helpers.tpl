{{- define "music-assistant.name" -}}
{{- .Chart.Name | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "music-assistant.fullname" -}}
{{- if contains .Chart.Name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name .Chart.Name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}

{{- define "music-assistant.labels" -}}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" }}
{{ include "music-assistant.selectorLabels" . }}
app.kubernetes.io/version: {{ .Values.image.tag | default .Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{- define "music-assistant.selectorLabels" -}}
app.kubernetes.io/name: {{ include "music-assistant.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{- define "music-assistant.image" -}}
{{ .Values.image.repository }}:{{ .Values.image.tag | default .Chart.AppVersion }}
{{- end }}

{{- define "music-assistant.dataClaim" -}}
{{- .Values.persistence.data.existingClaim | default (printf "%s-data" (include "music-assistant.fullname" .)) }}
{{- end }}

{{- define "music-assistant.validate" -}}
{{- if not (has .Values.network.mode (list "multus" "host")) }}
{{- fail "network.mode must be multus or host" }}
{{- end }}
{{- if and (eq .Values.network.mode "multus") (not .Values.network.multus.name) }}
{{- fail "network.multus.name is required when network.mode is multus" }}
{{- end }}
{{- end }}

{{- define "music-assistant.networkSelection" -}}
{{- $multus := .Values.network.multus }}
{{- $element := dict "name" $multus.name "namespace" ($multus.namespace | default .Release.Namespace) "interface" $multus.interface }}
{{- list (merge $element $multus.extra) | toJson }}
{{- end }}
