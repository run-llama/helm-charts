{{/*
Parse Models Component Settings.
Consolidates enabled OCR, Layout, and Form Field Detection inference into one
Deployment (llamacloud-parse-models) running llamacloud-ocr-all-in-one.
*/}}
{{ define "llamacloud.component.llamaParseModels" }}
{{- $ocrEnabled := ((.Values.config).parseOcr).enabled | default false }}
{{- $layoutEnabled := ((.Values.config).parseLayoutDetection).enabled | default false }}
{{- $ffdetrEnabled := ((.Values.config).parseFormFieldDetection).enabled | default false }}
{{- if not (or $ocrEnabled $layoutEnabled $ffdetrEnabled) }}
{{-   fail "config.parseModels.allInOne requires at least one of config.parseOcr.enabled, config.parseLayoutDetection.enabled, or config.parseFormFieldDetection.enabled" }}
{{- end }}
{{- $gpu := ((.Values.config).parseModels).gpu | default false }}
{{- $ocrGpu := and $ocrEnabled (((.Values.config).parseOcr).gpu | default false) }}
{{- $layoutGpu := and $layoutEnabled (((.Values.config).parseLayoutDetection).gpu | default false) }}
{{- $ffdetrGpu := and $ffdetrEnabled (((.Values.config).parseFormFieldDetection).gpu | default false) }}
{{- if not $gpu }}
{{-   if or $ocrGpu $layoutGpu $ffdetrGpu }}
{{-     fail "config.parseModels.gpu is false, but an absorbed model has gpu: true; set config.parseModels.gpu: true or disable the per-model gpu flag" }}
{{-   end }}
{{- end }}
{{- $ocrAuth := "" }}
{{- if $ocrEnabled }}
{{-   range (((.Values.llamaParseOcr).extraEnvVariables) | default list) }}
{{-     if eq (index . "name" | default "") "VLLM_API_KEY" }}
{{-       $ocrAuth = toYaml . }}
{{-     end }}
{{-   end }}
{{- end }}
{{- $layoutAuth := "" }}
{{- if $layoutEnabled }}
{{-   range (((.Values.llamaParseLayoutDetectionApi).extraEnvVariables) | default list) }}
{{-     if eq (index . "name" | default "") "VLLM_API_KEY" }}
{{-       $layoutAuth = toYaml . }}
{{-     end }}
{{-   end }}
{{- end }}
{{- $ffdetrAuth := "" }}
{{- if $ffdetrEnabled }}
{{-   range (((.Values.llamaParseFormFieldDetectionApi).extraEnvVariables) | default list) }}
{{-     if eq (index . "name" | default "") "VLLM_API_KEY" }}
{{-       $ffdetrAuth = toYaml . }}
{{-     end }}
{{-   end }}
{{- end }}
{{- $modelsAuth := "" }}
{{- range (((.Values.llamaParseModels).extraEnvVariables) | default list) }}
{{-   if eq (index . "name" | default "") "VLLM_API_KEY" }}
{{-     $modelsAuth = toYaml . }}
{{-   end }}
{{- end }}
{{- if and $ffdetrEnabled (or (ne $ocrAuth "") (ne $layoutAuth "") (ne $ffdetrAuth "") (ne $modelsAuth "")) }}
{{-   fail "config.parseModels.allInOne cannot absorb config.parseFormFieldDetection when VLLM_API_KEY is set on llamaParseModels or an absorbed workload: the Parse worker calls in-cluster FFDETR_ENDPOINT without a bearer token" }}
{{- end }}
{{- if and $ocrEnabled $layoutEnabled (ne $ocrAuth $layoutAuth) }}
{{-   fail "config.parseModels.allInOne cannot reconcile conflicting VLLM_API_KEY entries on llamaParseOcr and the enabled Layout workload; align VLLM_API_KEY across absorbed workloads and llamaParseModels.extraEnvVariables" }}
{{- end }}
{{- $requiredAuth := $ocrAuth | default $layoutAuth }}
{{- if $requiredAuth }}
{{-   if ne $modelsAuth $requiredAuth }}
{{-     $bothAuth := and (ne $ocrAuth "") (ne $layoutAuth "") }}
{{-     $authSource := ternary "OCR and Layout" (ternary "OCR" "Layout" (ne $ocrAuth "")) $bothAuth }}
{{-     $deploymentWord := ternary "deployments" "deployment" $bothAuth }}
{{-     fail (printf "config.parseModels.allInOne suppresses the standalone %s %s; move or match VLLM_API_KEY on llamaParseModels.extraEnvVariables so %s requests stay authenticated" $authSource $deploymentWord $authSource) }}
{{-   end }}
{{- end }}
{{- $modeParts := list }}
{{- if $ocrEnabled }}{{- $modeParts = append $modeParts "ocr" }}{{- end }}
{{- if $layoutEnabled }}{{- $modeParts = append $modeParts "layout" }}{{- end }}
{{- if $ffdetrEnabled }}{{- $modeParts = append $modeParts "ffdetr" }}{{- end }}
{{- $mode := ternary "all" (join "," $modeParts) (eq (len $modeParts) 3) }}
{{- range (((.Values.llamaParseModels).extraEnvVariables) | default list) }}
{{-   if eq (index . "name" | default "") "ALL_IN_ONE_MODE" }}
{{-     $override := toString (index . "value") }}
{{-     $legacyAll := and $ocrEnabled $layoutEnabled (not $ffdetrEnabled) (eq $override "all") }}
{{-     if or (hasKey . "valueFrom") (not (hasKey . "value")) (and (ne $override $mode) (not $legacyAll)) }}
{{-       fail (printf "llamaParseModels.extraEnvVariables cannot set ALL_IN_ONE_MODE to anything other than inferred mode %q; ALL_IN_ONE_MODE is derived from config.parseOcr.enabled, config.parseLayoutDetection.enabled, and config.parseFormFieldDetection.enabled" $mode) }}
{{-     end }}
{{-   end }}
{{- end }}
{{- $component := (.Values.llamaParseModels | default dict) | deepCopy }}
{{- $component = set $component "prefix" "llamacloud.component.llamaParseModels" }}
{{- $component = set $component "name" "llamacloud-parse-models" }}
{{- $component = set $component "allInOneMode" $mode }}
{{- $component = set $component "ffdetrEnabled" $ffdetrEnabled }}
{{- $component = set $component "gpuEnabled" $gpu }}
{{- $suffix := ternary "" "-cpu" $gpu }}
{{- $defaultImage := printf "docker.io/llamaindex/llamacloud-ocr-all-in-one:%s%s" .Chart.AppVersion $suffix }}
{{- /* The -cpu suffix applies to the default tag only; an explicit image override is used verbatim. */}}
{{- $component = set $component "image" ( ($.Values.llamaParseModels).image | default $defaultImage ) }}
{{- $component = set $component "imagePullPolicy" ( ($.Values.llamaParseModels).imagePullPolicy | default "IfNotPresent" ) }}
{{- $component = set $component "terminationGracePeriodSeconds" ( ($.Values.llamaParseModels).terminationGracePeriodSeconds | default 60 ) }}
{{- $component = set $component "port" 8080 }}
{{- $component = set $component "skipDefaultEnv" true }}
{{- $component = set $component "command" ( ($.Values.llamaParseModels).command | default (list "serve") ) }}
{{- $component | toYaml }}
{{- end }}

{{/*
Parse Models Resources.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.llamaParseModels.resources" }}
{{- $gpuResourceName := (.component).gpuResourceName | default "nvidia.com/gpu" }}
{{- $gpuCount := (.component).gpuCount | default 1 }}
requests:
  cpu: {{ (((.component).resources).requests).cpu | default "2" }}
  memory: {{ (((.component).resources).requests).memory | default "12Gi" }}
  {{- with ((((.component).resources).requests)) }}{{- with (index . "ephemeral-storage") }}
  ephemeral-storage: {{ . }}
  {{- end }}{{- end }}
  {{- if (.component).gpuEnabled }}
  {{ $gpuResourceName }}: {{ $gpuCount }}
  {{- end }}
limits:
  cpu: {{ (((.component).resources).limits).cpu | default "4" }}
  memory: {{ (((.component).resources).limits).memory | default "16Gi" }}
  {{- with ((((.component).resources).limits)) }}{{- with (index . "ephemeral-storage") }}
  ephemeral-storage: {{ . }}
  {{- end }}{{- end }}
  {{- if (.component).gpuEnabled }}
  {{ $gpuResourceName }}: {{ $gpuCount }}
  {{- end }}
{{- end }}

{{/*
Parse Models Liveness Probe.
All chart ALL_IN_ONE_MODE modes (all, or any non-empty subset of ocr,layout,ffdetr) serve readiness on /health.
*/}}
{{ define "llamacloud.component.llamaParseModels.livenessProbe" }}
httpGet:
  path: /health
  port: http
initialDelaySeconds: 10
periodSeconds: 15
successThreshold: 1
timeoutSeconds: 5
failureThreshold: 5
{{- end }}

{{/*
Parse Models Readiness Probe.
*/}}
{{ define "llamacloud.component.llamaParseModels.readinessProbe" }}
httpGet:
  path: /health
  port: http
initialDelaySeconds: 10
periodSeconds: 15
successThreshold: 1
timeoutSeconds: 5
failureThreshold: 5
{{- end }}

{{/*
Parse Models Startup Probe.
*/}}
{{ define "llamacloud.component.llamaParseModels.startupProbe" }}
{{- include "llamacloud.httpStartupProbe" (dict "path" "/health" "initialDelaySeconds" 10 "periodSeconds" 15) }}
{{- end }}

{{/*
Parse Models Environment Variables.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.llamaParseModels.env" }}
{{- $extra := list }}
{{- range ((.component).extraEnvVariables | default list) }}
{{-   if ne (index . "name" | default "") "ALL_IN_ONE_MODE" }}
{{-     $extra = append $extra . }}
{{-   end }}
{{- end }}
- name: ALL_IN_ONE_MODE
  value: {{ (.component).allInOneMode | quote }}
{{- if (.component).ffdetrEnabled }}
- name: FFDETR_TEXTBOX_MIN_SCORE
  value: "0.35"
- name: FFDETR_SIGNATURE_MIN_SCORE
  value: "0.35"
- name: FFDETR_CHOICE_MIN_SCORE
  value: "0.30"
{{- end }}
{{- include "llamacloud.fips.goEnv" .root }}
{{- if $extra }}
{{ toYaml $extra }}
{{- end }}
{{- end }}

{{/*
Parse Models Environment Variables from Secrets and ConfigMaps.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.llamaParseModels.envFrom" }}
{{- include "llamacloud.secrets.license" .root}}
{{- if (include "llamacloud.component.llamaParseModels.configMap" $) }}
- configMapRef:
    name: {{ .component.name }}
{{- end }}
{{- if (include "llamacloud.component.llamaParseModels.secret" $) }}
- secretRef:
    name: {{ .component.name }}
{{- end }}
{{- end }}

{{/*
Parse Models Secret.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.llamaParseModels.secret" }}
{{- end }}

{{/*
Parse Models ConfigMap.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.llamaParseModels.configMap" }}
{{- end }}

{{/*
Parse Models Volume Mounts.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.llamaParseModels.volumeMounts" }}
- mountPath: /tmp
  name: tmp
{{- if (.component).volumeMounts }}
{{ toYaml (.component).volumeMounts }}
{{- end }}
{{- end }}

{{/*
Parse Models Volumes.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.llamaParseModels.volumes" }}
- emptyDir: {}
  name: tmp
{{- if (.component).volumes }}
{{ toYaml (.component).volumes }}
{{- end }}
{{- end }}
