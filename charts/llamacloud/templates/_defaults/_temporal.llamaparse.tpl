{{/*
Temporal Parse Component Settings.
*/}}
{{ define "llamacloud.component.temporal.llamaParse" }}
{{- $component := ($.Values.temporalWorkloads).llamaParse }}
{{- $component = set $component "prefix" "llamacloud.component.temporal.llamaParse" }}
{{- $component = set $component "name" "llamacloud-temporal-parse" }}
{{- if ((.Values.config).parse).multiActivityWorkflowEnabled }}
{{- $component = set $component "workerRole" "consolidated" }}
{{- end }}
{{- include "llamacloud.parseResourceTuner.autoscaling" (dict "component" $component "root" $) }}
{{- $component = set $component "image" ( (($.Values.temporalWorkloads).llamaParse).image | default ( print "docker.io/llamaindex/llamacloud-llamaparse:" .Chart.AppVersion ) ) }}
{{- $component = set $component "imagePullPolicy" ( (($.Values.temporalWorkloads).llamaParse).imagePullPolicy | default "IfNotPresent" ) }}
{{- $component = set $component "port" 8003 }}
{{/* LD_PRELOAD is scoped to the node process (not a container ENV) so
     jemalloc isn't inherited by Puppeteer's Chromium children, which SIGSEGV
     when a foreign
     allocator is preloaded into their address space. */}}
{{/* Use /bin/sh, not /bin/bash: the Chainguard-based worker image is busybox-only
     (no bash). Hardcoding /bin/bash crashlooped these workers with
     `exec: "/bin/bash": stat /bin/bash: no such file or directory`. The command body
     is POSIX-sh compatible; sh + jemalloc preload + node were verified on the image. */}}
{{- $component = set $component "command" (list "/bin/sh" "-c" "node dist/worker/bootPrewarm.js & LD_PRELOAD=$JEMALLOC_PATH exec node --max-old-space-size=$MAX_OLD_SPACE_SIZE dist/worker/temporal/bundle-worker.mjs") }}
{{/* Must outlive the worker's own graceful drain: on SIGTERM the TS worker
     stops polling and drains in-flight parse activities for up to 14m, forcing
     exit at 15m (worker.ts shutdownGraceTime). The chart-wide 30s default
     SIGKILLed pods mid-drain, so any scale-in during a parse killed the
     activity; a job whose retry landed on another scale-in victim exhausted
     its Temporal attempts and failed. */}}
{{- $component = set $component "terminationGracePeriodSeconds" ( (($.Values.temporalWorkloads).llamaParse).terminationGracePeriodSeconds | default 960 ) }}
{{- $component = set $component "usesS3" "true" }}
{{- $component = set $component "docConvertClient" true }}
{{- $component | toYaml }}
{{- end }}

{{/*
Temporal Parse Quarantine Component Settings.

The isolated poison-document lane. Deliberately NOT its own template family:
`prefix` stays on llamacloud.component.temporal.llamaParse so every
resources/probe/env/envFrom/volumes sub-template below is shared rather than
copied — only the Deployment name, image, pull policy, command and worker role
differ.

`workerRole` is set HERE rather than left to per-install extraEnvVariables: the
worker runs the same entrypoint as the normal one, and PARSE_WORKER_ROLE is the
only thing that makes it poll parse-quarantine-queue. Leaving it to the caller
means flipping quarantineWorkerEnabled alone boots a second worker on the
NORMAL queue — a silent loss of the isolation this lane exists for. The shared
env define below reads the key; extraEnvVariables stay additive on top.

Activated only when config.parse.quarantineWorkerEnabled is true — see
llamacloud.components in _common.tpl.
*/}}
{{ define "llamacloud.component.temporal.llamaParseQuarantine" }}
{{- $component := ($.Values.temporalWorkloads).llamaParseQuarantine }}
{{- $component = set $component "prefix" "llamacloud.component.temporal.llamaParse" }}
{{- $component = set $component "name" "llamacloud-temporal-parse-quarantine" }}
{{- $component = set $component "workerRole" "quarantine" }}
{{- $component = set $component "image" ( (($.Values.temporalWorkloads).llamaParseQuarantine).image | default ( print "docker.io/llamaindex/llamacloud-llamaparse:" .Chart.AppVersion ) ) }}
{{- $component = set $component "imagePullPolicy" ( (($.Values.temporalWorkloads).llamaParseQuarantine).imagePullPolicy | default "IfNotPresent" ) }}
{{- $component = set $component "port" 8003 }}
{{/* Same entrypoint as llamaParse above; see that block for why /bin/sh and
     why LD_PRELOAD is scoped to the node process rather than a container ENV. */}}
{{- $component = set $component "command" (list "/bin/sh" "-c" "node dist/worker/bootPrewarm.js & LD_PRELOAD=$JEMALLOC_PATH exec node --max-old-space-size=$MAX_OLD_SPACE_SIZE dist/worker/temporal/bundle-worker.mjs") }}
{{/* Same drain semantics as llamaParse above — see that block. */}}
{{- $component = set $component "terminationGracePeriodSeconds" ( (($.Values.temporalWorkloads).llamaParseQuarantine).terminationGracePeriodSeconds | default 960 ) }}
{{- $component = set $component "usesS3" "true" }}
{{- $component = set $component "docConvertClient" true }}
{{- $component | toYaml }}
{{- end }}

{{/*
Temporal Parse Resources.

Shared by the llamaParse and llamaParseQuarantine components (both carry
prefix llamacloud.component.temporal.llamaParse), as are every probe, env,
envFrom, configMap, secret, volumeMounts and volumes define below.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.temporal.llamaParse.resources" }}
requests:
  cpu: {{ (((.component).resources).requests).cpu | default "3" }}
  memory: {{ (((.component).resources).requests).memory | default "6Gi" }}
  {{- with ((((.component).resources).requests)) }}{{- with (index . "ephemeral-storage") }}
  ephemeral-storage: {{ . }}
  {{- end }}{{- end }}
limits:
  cpu: {{ (((.component).resources).limits).cpu | default "7" }}
  memory: {{ (((.component).resources).limits).memory | default "13Gi" }}
  {{- with ((((.component).resources).limits)) }}{{- with (index . "ephemeral-storage") }}
  ephemeral-storage: {{ . }}
  {{- end }}{{- end }}
{{- end }}

{{/*
Temporal Parse Liveness Probe.
*/}}
{{ define "llamacloud.component.temporal.llamaParse.livenessProbe" }}
httpGet:
  path: /healthcheck
  port: http
initialDelaySeconds: 30
periodSeconds: 30
timeoutSeconds: 5
failureThreshold: 10
{{- end }}

{{/*
Temporal Parse Readiness Probe.
*/}}
{{ define "llamacloud.component.temporal.llamaParse.readinessProbe" }}
httpGet:
  path: /healthcheck
  port: http
initialDelaySeconds: {{ dig "readinessProbe" "initialDelaySeconds" 30 .component }}
periodSeconds: {{ dig "readinessProbe" "periodSeconds" 30 .component }}
timeoutSeconds: 5
failureThreshold: 10
{{- end }}

{{/*
Temporal Parse Startup Probe.
*/}}
{{ define "llamacloud.component.temporal.llamaParse.startupProbe" }}
{{- include "llamacloud.httpStartupProbe" (dict "path" "/healthcheck" "initialDelaySeconds" (dig "startupProbe" "initialDelaySeconds" 30 .component) "periodSeconds" (dig "startupProbe" "periodSeconds" 30 .component) "windowSeconds" 330) }}
{{- end }}

{{/*
Temporal Parse Environment Variables.

Shared by llamaParse and llamaParseQuarantine. `workerRole` is set by the
component define. Quarantine binds to parse-quarantine-queue. The normal
component uses consolidated when multiActivityWorkflowEnabled is on and
omits the role when it is off.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.temporal.llamaParse.env" }}
{{- if .root.Values.docConvert.chromium.enabled }}
- name: PARSE_DOC_CONVERT_CHROMIUM_URL
  value: "http://doc-convert-chromium-headless:8080"
{{- end }}
{{- if .root.Values.docConvert.libreoffice.enabled }}
- name: PARSE_DOC_CONVERT_LIBREOFFICE_URL
  value: "http://doc-convert-libreoffice-headless:8080"
{{- end }}
{{- if (.component).workerRole }}
- name: PARSE_WORKER_ROLE
  value: {{ (.component).workerRole | quote }}
{{- end }}
{{- if eq ((.component).workerRole | toString) "consolidated" }}
{{- include "llamacloud.parseResourceTuner.env" .root }}
{{- end }}
{{- include "llamacloud.managedInference.env" (dict "root" .root "tokenNames" (include "llamacloud.managedInference.parseTokenNames" .root | fromYamlArray)) }}
{{- if ne ((.root.Values.config).parse).ocriaCapacityRetryBudgetMs nil }}
- name: OCRIA_CAPACITY_RETRY_BUDGET_MS
  value: {{ ((.root.Values.config).parse).ocriaCapacityRetryBudgetMs | quote }}
{{- end }}
{{- with ((.root.Values.config).parse).pageSemaphore }}
{{- $buckets := deepCopy . }}
{{- range $tier := list "cost_effective" "agentic" }}
{{- if hasKey $buckets $tier }}
{{- $_ := set $buckets (printf "model:ocria-1:%s" $tier) (index $buckets $tier) }}
{{- end }}
{{- end }}
- name: PARSE_PAGE_SEMAPHORE_BUCKET_SCALING
  value: {{ $buckets | mustToJson | quote }}
{{- end }}
{{- include "llamacloud.tls.env" (dict "root" .root "redisNode" true "temporal" true) }}
{{ include "llamacloud.parseWorkflow.extraEnv" . }}
{{- end }}

{{/*
Temporal Parse Environment Variables from Secrets and ConfigMaps.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.temporal.llamaParse.envFrom" }}
{{- include "llamacloud.secrets.license" .root}}
- configMapRef:
    name: bucket-config
- configMapRef:
    name: urls-config
- configMapRef:
    name: concurrency-config
- configMapRef:
    name: temporal-connection-config
{{- if (include "llamacloud.component.temporal.llamaParse.configMap" $ ) }}
- configMapRef:
    name: {{ .component.name }}
{{- end }}
{{- if (include "llamacloud.component.temporal.llamaParse.secret" $) }}
- secretRef:
    name: {{ .component.name }}
{{- end }}
- secretRef:
    name: bucket-secret
{{- include "llamacloud.secrets.redis" .root }}
{{- include "llamacloud.secrets.openAi" .root }}
{{- include "llamacloud.secrets.anthropic" .root }}
{{- include "llamacloud.secrets.gemini" .root }}
{{- include "llamacloud.secrets.azureOpenAi" .root }}
{{- include "llamacloud.secrets.awsBedrock" .root }}
{{- include "llamacloud.secrets.googleVertexAi" .root }}
{{- include "llamacloud.secrets.llmProviderConfigs" .root }}
{{- end }}

{{/*
Temporal Parse Secret.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.temporal.llamaParse.secret" }}
{{- end }}

{{/*
Temporal Parse ConfigMap. 

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.temporal.llamaParse.configMap" }}
DEBUG_MODE: {{ ((.root.Values.config).parse).debugMode | default false | quote }}
{{- /* Installs keep running legacy Parse tier versions as pinned; SaaS
   runs them as each tier's latest. */}}
LLAMAPARSE_DO_NOT_RETIRE_LEGACY_TIER_VERSIONS: "true"
OCR_LANGUAGE_DETECTION_ENABLED: {{ ((.root.Values.config).parse).ocrLanguageDetectionEnabled | default false | quote }}

{{- if ((.root.Values.config).parse).preferedPremiumModel }}
PREFERED_PREMIUM_MODE_MODEL: {{ ((.root.Values.config).parse).preferedPremiumModel | quote }}
{{- end }}
{{if ((.root.Values.config).parse).writeDirectory }}
LLAMAPARSE_WRITE_DIRECTORY: {{ ((.root.Values.config).parse).writeDirectory | quote }}
{{- end}}
{{- end }}

{{/*
Temporal Parse Volume Mounts.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.temporal.llamaParse.volumeMounts" }}
- mountPath: /tmp
  name: tmp
{{- include "llamacloud.tls.volumeMounts" (dict "root" .root "redisNode" true "temporal" true) }}
{{- if (.component).volumeMounts }}
{{ toYaml (.component).volumeMounts }}
{{- end }}
{{- end }}

{{/*
Temporal Parse Volumes.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.temporal.llamaParse.volumes" }}
- emptyDir: {}
  name: tmp
{{- include "llamacloud.tls.volumes" (dict "root" .root "redisNode" true "temporal" true) }}
{{- if (((.root.Values.config).storageBuckets).s3proxy.enabled | default false) }}
- emptyDir: {}
  name: s3proxy-tmp
{{- end }}
{{- if (.component).volumes }}
{{ toYaml (.component).volumes }}
{{- end }}
{{- end }}
