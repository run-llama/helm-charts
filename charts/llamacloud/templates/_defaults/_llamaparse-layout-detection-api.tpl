{{/*
Canonical Layout component settings (Deployment and Service `llamacloud-layout`).
*/}}
{{ define "llamacloud.component.llamaParseLayoutDetectionApi" }}
{{- $component := .Values.llamaParseLayoutDetectionApi }}
{{- $component = set $component "prefix" "llamacloud.component.llamaParseLayoutDetectionApi" }}
{{- $component = set $component "name" "llamacloud-layout" }}
{{- $component = set $component "gpuEnabled" ((.Values.config).parseLayoutDetection).gpu }}
{{- $defaultImage := printf "docker.io/llamaindex/llamacloud-layout-detection-api-v3:%s" .Chart.AppVersion }}
{{- /* CPU mode pulls the separately published -cpu build. The suffix applies only
     to the default tag. An explicit image is used unchanged. */}}
{{- if not (((.Values.config).parseLayoutDetection).gpu) }}
{{- $defaultImage = printf "%s-cpu" $defaultImage }}
{{- end }}
{{- $configuredImage := ($.Values.llamaParseLayoutDetectionApi).image }}
{{- if or (not $configuredImage) (hasPrefix "docker.io/llamaindex/llamacloud-layout-detection-api:" $configuredImage) }}
{{- $configuredImage = $defaultImage }}
{{- end }}
{{- $component = set $component "image" $configuredImage }}
{{- $component = set $component "imagePullPolicy" ( ($.Values.llamaParseLayoutDetectionApi).imagePullPolicy | default "IfNotPresent" ) }}
{{- $component = set $component "terminationGracePeriodSeconds" ( ($.Values.llamaParseLayoutDetectionApi).terminationGracePeriodSeconds | default 60 ) }}
{{- $component = set $component "port" 8000 }}
{{- $component = set $component "skipDefaultEnv" true }}
{{- $component | toYaml }}
{{- end }}

{{/*
Parse Layout Detection Resources.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.llamaParseLayoutDetectionApi.resources" }}
{{- $gpuResourceName := (.component).gpuResourceName | default "nvidia.com/gpu" }}
{{- $gpuCount := (.component).gpuCount | default 1 }}
requests:
  cpu: {{ (((.component).resources).requests).cpu | default "1" }}
  memory: {{ (((.component).resources).requests).memory | default "8Gi" }}
  {{- with ((((.component).resources).requests)) }}{{- with (index . "ephemeral-storage") }}
  ephemeral-storage: {{ . }}
  {{- end }}{{- end }}
  {{- if (.component).gpuEnabled }}
  {{ $gpuResourceName }}: {{ $gpuCount }}
  {{- end }}
limits:
  cpu: {{ (((.component).resources).limits).cpu | default "2" }}
  memory: {{ (((.component).resources).limits).memory | default "16Gi" }}
  {{- with ((((.component).resources).limits)) }}{{- with (index . "ephemeral-storage") }}
  ephemeral-storage: {{ . }}
  {{- end }}{{- end }}
  {{- if (.component).gpuEnabled }}
  {{ $gpuResourceName }}: {{ $gpuCount }}
  {{- end }}
{{- end }}

{{/*
Parse Layout Detection Liveness Probe.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.llamaParseLayoutDetectionApi.livenessProbe" }}
httpGet:
  path: /health
  port: http
initialDelaySeconds: 30
periodSeconds: 15
successThreshold: 1
timeoutSeconds: 5
failureThreshold: 5
{{- end }}

{{/*
Parse Layout Detection Readiness Probe.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.llamaParseLayoutDetectionApi.readinessProbe" }}
httpGet:
  path: /health
  port: http
initialDelaySeconds: 15
periodSeconds: 15
successThreshold: 1
timeoutSeconds: 5
failureThreshold: 5
{{- end }}

{{/*
Parse Layout Detection Startup Probe.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.llamaParseLayoutDetectionApi.startupProbe" }}
httpGet:
  path: /health
  port: http
initialDelaySeconds: 30
periodSeconds: 15
successThreshold: 1
timeoutSeconds: 5
failureThreshold: 10
{{- end }}

{{/*
Parse Layout Detection Environment Variables.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.llamaParseLayoutDetectionApi.env" }}
- name: LAYOUT_DEVICE
  value: {{ ternary "cuda" "cpu" (.component).gpuEnabled | quote }}
{{- include "llamacloud.fips.goEnv" .root }}
{{- if (.component).extraEnvVariables }}
{{ toYaml (.component).extraEnvVariables }}
{{- end }}
{{- end }}

{{/*
Parse Layout Detection Environment Variables from Secrets and ConfigMaps.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.llamaParseLayoutDetectionApi.envFrom" }}
{{- include "llamacloud.secrets.license" .root}}
{{- if (include "llamacloud.component.llamaParseLayoutDetectionApi.configMap" $) }}
- configMapRef:
    name: {{ .component.name }}
{{- end }}
{{- if (include "llamacloud.component.llamaParseLayoutDetectionApi.secret" $) }}
- secretRef:
    name: {{ .component.name }}
{{- end }}
{{- end }}

{{/*
Parse Layout Detection Secret.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.llamaParseLayoutDetectionApi.secret" }}
{{- end }}

{{/*
Parse Layout Detection ConfigMap.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.llamaParseLayoutDetectionApi.configMap" }}
{{- end }}

{{/*
Parse Layout Detection Volume Mounts.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.llamaParseLayoutDetectionApi.volumeMounts" }}
- mountPath: /tmp
  name: tmp
{{- if (.component).volumeMounts }}
{{ toYaml (.component).volumeMounts }}
{{- end }}
{{- end }}

{{/*
Parse Layout Detection Volumes.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.llamaParseLayoutDetectionApi.volumes" }}
- emptyDir: {}
  name: tmp
{{- if (.component).volumes }}
{{ toYaml (.component).volumes }}
{{- end }}
{{- end }}
