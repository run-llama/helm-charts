{{/*
Labels

Parameters:
- name: The name of the component
- root: $
*/}}
{{ define "llamacloud.labels" }}
{{- if .root.Values.commonLabels }}
{{ .root.Values.commonLabels | toYaml }}
{{- end }}
app.kubernetes.io/instance: {{ .root.Release.Name }}
app.kubernetes.io/managed-by: {{ .root.Release.Service }}
{{- if .name }}
app.kubernetes.io/name: {{ .name | quote }}
{{- end }}
{{- end }}

{{/*
HTTP startup probe. failureThreshold is rounded up so the pod always gets at least
windowSeconds (default 480s) to start, whatever the delay and period.

Parameters:
- path: The health check path
- initialDelaySeconds: Seconds after container start before the first check
- periodSeconds: Seconds between checks
- windowSeconds: Optional startup budget in seconds (defaults to 480)
*/}}
{{ define "llamacloud.httpStartupProbe" }}
{{- $windowSeconds := .windowSeconds | default 480 }}
httpGet:
  path: {{ .path }}
  port: http
initialDelaySeconds: {{ .initialDelaySeconds }}
periodSeconds: {{ .periodSeconds }}
timeoutSeconds: 5
failureThreshold: {{ max 1 (div (add (sub $windowSeconds .initialDelaySeconds) .periodSeconds -1) .periodSeconds) }}
{{- end }}

{{/*
Annotations

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.annotations" }}
{{- /* Merge commonAnnotations + per-component annotations with component taking
       precedence on collision. Emitting both in sequence without dedup (prior
       behavior) produced duplicate YAML mapping keys and broke downstream parsers. */}}
{{- $merged := dict }}
{{- range $key, $value := .root.Values.commonAnnotations }}
{{-   $merged = set $merged $key $value }}
{{- end }}
{{- if .component }}
{{-   range $key, $value := .component.annotations }}
{{-     $merged = set $merged $key $value }}
{{-   end }}
{{- end }}
{{- range $key, $value := $merged }}
{{ $key }}: {{ $value | quote }}
{{- end }}
{{- end }}

{{/*
Pod Annotations

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.podAnnotations" }}
{{- /* See llamacloud.annotations above for dedup rationale. */}}
{{- $merged := dict }}
{{- range $key, $value := .root.Values.commonAnnotations }}
{{-   $merged = set $merged $key $value }}
{{- end }}
{{- /* Only the S3Proxy sidecar talks to Azure Blob, so the workload identity webhook
       skips the main container and its token stays out of the application process. */}}
{{- if and .component .component.usesS3 (include "llamacloud.s3proxy.azureWorkloadIdentity" .root) }}
{{-   $merged = set $merged "azure.workload.identity/skip-containers" .component.name }}
{{- end }}
{{- if .component }}
{{-   range $key, $value := .component.podAnnotations }}
{{-     $merged = set $merged $key $value }}
{{-   end }}
{{- end }}
{{- $llms := .root.Values.config.llms | default dict }}
{{- $llmConsumers := list "llamacloud.component.backend" "llamacloud.component.temporal.worker" "llamacloud.component.temporal.llamaParse" }}
{{- if and .component (has .component.prefix $llmConsumers) }}
{{-   $llmConfig := dict "providerConfigs" ($llms.providerConfigs | default list) }}
{{-   if $llms.modelPolicy }}
{{-     $llmConfig = set $llmConfig "modelPolicy" $llms.modelPolicy }}
{{-   end }}
{{-   $merged = set $merged "checksum/llm-provider-configs" ($llmConfig | toJson | sha256sum) }}
{{- end }}
{{- /* Env from a Secret is read at container start, so a changed gateway URL or key restarts its consumers. */}}
{{- $gatewayConsumers := list "llamacloud.component.backend" "llamacloud.component.temporal.worker" "llamacloud.component.temporal.llamaParse" }}
{{- if and .component (has .component.prefix $gatewayConsumers) (include "llamacloud.managedInference.url" .root) }}
{{-   $merged = set $merged "checksum/managed-inference" (.root.Values.config.managedInference | toJson | sha256sum) }}
{{- end }}
{{- /* Usage writers read credit rate overrides from common-config at container start, so a rate change restarts them. */}}
{{- $creditRateConsumers := list "llamacloud.component.backend" "llamacloud.component.temporal.worker" }}
{{- $creditRates := ((.root.Values.config).usageCaps).creditRateOverrides }}
{{- if and .component (has .component.prefix $creditRateConsumers) $creditRates }}
{{-   $merged = set $merged "checksum/credit-rate-overrides" ($creditRates | toJson | sha256sum) }}
{{- end }}
{{- /* Parse workers read OCR_SERVER_URL, LAYOUT_EXTRACTION_V3_ENDPOINT, and FFDETR_ENDPOINT from urls-config at container start, so consolidated endpoint changes restart them. */}}
{{- if and .component (eq .component.prefix "llamacloud.component.temporal.llamaParse") (((.root.Values.config).parseModels).allInOne | default false) (not (include "llamacloud.managedInference.url" .root)) }}
{{-   $ocrEnabled := ((((.root.Values.config).parseOcr).enabled) | default false) }}
{{-   $layoutEnabled := ((((.root.Values.config).parseLayoutDetection).enabled) | default false) }}
{{-   $ffdetrEnabled := ((((.root.Values.config).parseFormFieldDetection).enabled) | default false) }}
{{-   $parseModelsConfig := dict "allInOne" true "ocrEnabled" $ocrEnabled "layoutEnabled" $layoutEnabled }}
{{-   if $ffdetrEnabled }}
{{-     $parseModelsConfig = set $parseModelsConfig "ffdetrEnabled" true }}
{{-   end }}
{{-   $merged = set $merged "checksum/parse-models" ($parseModelsConfig | toJson | sha256sum) }}
{{- end }}
{{- range $key, $value := $merged }}
{{ $key }}: {{ $value | quote }}
{{- end }}
{{- end }}

{{/*
Security Context

Parameters:
- component: The component configuration in values.yaml
*/}}
{{ define "llamacloud.podSecurityContext" }}
{{- if not .component.podSecurityContext }}
runAsUser: 1000
runAsGroup: 1000
fsGroup: 1000
seccompProfile:
  type: RuntimeDefault
{{- else }}
{{ toYaml .component.podSecurityContext }}
{{- end }}
{{- end }}

{{/*
Security Context

Parameters:
- component: The component configuration in values.yaml
*/}}
{{ define "llamacloud.securityContext" }}
{{- if not .component.securityContext }}
allowPrivilegeEscalation: false
capabilities:
  drop:
  - all
privileged: false
readOnlyRootFilesystem: true
runAsGroup: 1000
runAsNonRoot: true
runAsUser: 1000
{{- else }}
{{ toYaml .component.securityContext }}
{{- end }}
{{- end }}

{{/*
Activated Components
*/}}
{{- define "llamacloud.components" }}
{{- $activated := dict }}
{{- $activated = set $activated "backend" (include "llamacloud.component.backend" . | fromYaml) }}
{{- if (($.Values.config).frontend).enabled }}
{{- $activated = set $activated "frontend" (include "llamacloud.component.frontend" . | fromYaml) }}
{{- end }}
{{- /* MCP serves agent clients against this deployment's own LlamaCloud. Off by
       default: it is optional, and its image is not part of the base install. */}}
{{- if (($.Values.config).mcp).enabled }}
{{- $activated = set $activated "mcp" (include "llamacloud.component.mcp" . | fromYaml) }}
{{- end }}
{{- /* With a managed inference gateway, Parse calls these GPU services there (urls-config). */}}
{{- if not (include "llamacloud.managedInference.url" .) }}
{{- $parseModelsAllInOne := ((($.Values.config).parseModels).allInOne | default false) }}
{{- if $parseModelsAllInOne }}
{{-   $activated = set $activated "llamaParseModels" (include "llamacloud.component.llamaParseModels" . | fromYaml) }}
{{- else }}
{{-   if (($.Values.config).parseOcr).enabled }}
{{-     $activated = set $activated "llamaParseOcr" (include "llamacloud.component.llamaParseOcr" . | fromYaml) }}
{{-   end }}
{{-   if (($.Values.config).parseLayoutDetection).enabled }}
{{-     $activated = set $activated "llamaParseLayoutDetectionApi" (include "llamacloud.component.llamaParseLayoutDetectionApi" . | fromYaml) }}
{{-   end }}
{{- /* Form-field detection runs the FFDetr detector in-cluster, for deployments
       with no Modal endpoint to call. Opt-in because it is a GPU-class workload
       when deployed standalone; consolidated into llamaParseModels when
       config.parseModels.allInOne is true. */}}
{{-   if (($.Values.config).parseFormFieldDetection).enabled }}
{{-     $activated = set $activated "llamaParseFormFieldDetectionApi" (include "llamacloud.component.llamaParseFormFieldDetectionApi" . | fromYaml) }}
{{-   end }}
{{- end }}
{{- end }}
{{- /* Temporal workloads. Temporal is required: v1 and v2 parse both dispatch
       as workflows, so these are activated unconditionally. */}}
{{- $activated = set $activated "temporalLlamaParse" (include "llamacloud.component.temporal.llamaParse" . | fromYaml) }}
{{- /* Quarantine parse worker: opt-in, so a BYOC/single-tenant install that
       does not set the flag renders exactly what it rendered before this key
       existed. Ungated activation would put an idle quarantine pod in every
       install, for a queue nothing dispatches to there. */}}
{{- if (($.Values.config).parse).quarantineWorkerEnabled }}
{{- $activated = set $activated "temporalLlamaParseQuarantine" (include "llamacloud.component.temporal.llamaParseQuarantine" . | fromYaml) }}
{{- end }}
{{- range $workerName, $workerConfig := .Values.temporalWorkloads.workers }}
{{- $activated = set $activated $workerName (include "llamacloud.component.temporal.worker" (dict "name" $workerName "component" $workerConfig "appVersion" $.Chart.AppVersion) | fromYaml) }}
{{- end }}
{{- $activated | toYaml }}
{{- end }}

{{/*
Ingress Scheme
*/}}
{{- define "llamacloud.ingress.scheme" }}http{{ if .Values.ingress.tlsSecretName }}s{{ end }}{{- end }}

{{/*
Renders a complete tree, even values that contains template.
*/}}
{{- define "llamacloud.render" }}
  {{- if typeIs "string" .value }}
    {{- tpl .value .context }}
  {{ else }}
    {{- tpl (.value | toYaml) .context }}
  {{- end }}
{{- end }}

{{/*
Resolves the llama-agents control plane URL, or empty string when not configured.
Prefers deploy=true (in-cluster service) over controlPlaneUrl (external).
Usage: include "llamacloud.llamaAgents.url" .  (or .root when nested)
*/}}
{{- define "llamacloud.llamaAgents.url" -}}
{{- if .Values.llamaAgents.deploy -}}
http://llama-agents-service:80
{{- else if .Values.llamaAgents.controlPlaneUrl -}}
{{- .Values.llamaAgents.controlPlaneUrl -}}
{{- end -}}
{{- end }}

{{/*
Explicit llamaAgents.enabled override, else derived from a resolvable URL.
Emits "true" or "" so callers can use it as a plain truthiness test. Shared so the
override cannot be honored in one place and missed in another — it gates both
IS_AGENT_DEPLOYMENTS_ENABLED and the worker's control-plane access.
Usage: include "llamacloud.llamaAgents.enabled" .  (or .root when nested)
*/}}
{{- define "llamacloud.llamaAgents.enabled" -}}
{{- if kindIs "bool" .Values.llamaAgents.enabled -}}
{{- if .Values.llamaAgents.enabled }}true{{ end -}}
{{- else if ne (include "llamacloud.llamaAgents.url" .) "" -}}
true
{{- end -}}
{{- end }}

{{/*
Per-product job cleanup windows for parse, extract and classify, as JSON:
{"windows": [{"product", "env", "days", "window"}, ...]}, in that product order, with one entry
per product whose deprecated legacy window renders. A product's retentionDays wins when set (an
explicit 0 included, so it is checked with kindIs "invalid"). With jobCleanup.retention unset, a
product without one keeps its pre-CLEANUP_RETENTION default (parse 30, extract and classify 14)
so chart upgrades keep their windows. With retention set and no retentionDays, the product has
no entry and follows CLEANUP_RETENTION.
- days: the worker's CLEANUP_<PRODUCT>_V2_RETENTION_DAYS value, as written in values.
- window: the frontend's JOB_RETENTION_<PRODUCT>, "<days>d", or "0" when days of 0 or less
  disable that product's cleanup.
Shared by the worker env and the frontend so the web app shows the windows cleanup uses.
Usage: (include "llamacloud.jobCleanup.productWindows" .root | fromJson).windows
*/}}
{{- define "llamacloud.jobCleanup.productWindows" -}}
{{- $cleanup := ((.Values.config).jobCleanup) | default dict }}
{{- $retention := $cleanup.retention }}
{{- $windows := list }}
{{- range $product := list (list "parse" "CLEANUP_PARSE_V2_RETENTION_DAYS" 30) (list "extract" "CLEANUP_EXTRACT_V2_RETENTION_DAYS" 14) (list "classify" "CLEANUP_CLASSIFY_V2_RETENTION_DAYS" 14) }}
{{- $days := (index $cleanup (index $product 0) | default dict).retentionDays }}
{{- if and (kindIs "invalid" $days) (kindIs "invalid" $retention) }}
{{- $days = index $product 2 }}
{{- end }}
{{- if not (kindIs "invalid" $days) }}
{{- $window := "0" }}
{{- if gt (int64 $days) 0 }}
{{- $window = printf "%dd" (int64 $days) }}
{{- end }}
{{- $windows = append $windows (dict "product" (index $product 0) "env" (index $product 1) "days" (toString $days) "window" $window) }}
{{- end }}
{{- end }}
{{- dict "windows" $windows | toJson }}
{{- end }}

{{/*
Temporal's address: the subchart's frontend Service when temporal.deploy=true,
otherwise the required temporal.host/port.

temporal.host is empty in subchart mode, so concatenating it with temporal.port
yields ":7233" — a well-formed address every client reads as localhost. Getting
this wrong therefore fails at runtime, not at render time.

qualifiedEndpoint adds namespace and cluster domain, for callers outside the
release namespace (KEDA evaluates scaler triggers from the keda-operator pod).
*/}}
{{- define "llamacloud.temporal.host" -}}
{{- if .Values.temporal.deploy -}}
{{- printf "%s-temporal-subchart-frontend" .Release.Name -}}
{{- else -}}
{{- if not (and .Values.temporal.host .Values.temporal.port) -}}
{{- fail "temporal.host and temporal.port are required when temporal.deploy is false" -}}
{{- end -}}
{{- .Values.temporal.host -}}
{{- end -}}
{{- end }}

{{- define "llamacloud.temporal.port" -}}
{{- if .Values.temporal.deploy -}}
7233
{{- else -}}
{{- if not (and .Values.temporal.host .Values.temporal.port) -}}
{{- fail "temporal.host and temporal.port are required when temporal.deploy is false" -}}
{{- end -}}
{{- .Values.temporal.port | toString -}}
{{- end -}}
{{- end }}

{{- define "llamacloud.temporal.endpoint" -}}
{{- printf "%s:%s" (include "llamacloud.temporal.host" .) (include "llamacloud.temporal.port" .) -}}
{{- end }}

{{- define "llamacloud.temporal.qualifiedEndpoint" -}}
{{- if .Values.temporal.deploy -}}
{{- printf "%s.%s.svc.cluster.local:%s" (include "llamacloud.temporal.host" .) .Release.Namespace (include "llamacloud.temporal.port" .) -}}
{{- else -}}
{{- include "llamacloud.temporal.endpoint" . -}}
{{- end -}}
{{- end }}

{{/*
GODEBUG for Go servers built with GOFIPS140 (OCR, layout). fips.enabled turns on FIPS 140-3
mode; their images default to fips140=off because SaaS runs the same images.

Parameters: the root context ($).
*/}}
{{- define "llamacloud.fips.goEnv" -}}
{{- if ((.Values.fips).enabled) }}
- name: GODEBUG
  value: "fips140=on"
{{- end }}
{{- end }}

{{/*
DIRECTORY_PAGING_ENABLED for the backend and the Temporal workers, the processes that choose
paged or inline directory workflows (backend/src/app/services_v2/common/directory_paging.md).
Renders nothing when off, which leaves the backend default of false.

Parameters: the root context ($).
*/}}
{{- define "llamacloud.directoryPaging.configMap" -}}
{{- if (((.Values.config).directoryPaging).enabled) }}
DIRECTORY_PAGING_ENABLED: "true"
{{- end }}
{{- end }}
