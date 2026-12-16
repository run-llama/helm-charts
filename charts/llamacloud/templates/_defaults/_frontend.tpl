{{/*
Frontend Component Settings.
*/}}
{{ define "llamacloud.component.frontend" }}
{{- $component := .Values.frontend }}
{{- $component = set $component "prefix" "llamacloud.component.frontend" }}
{{- $component = set $component "name" "llamacloud-web" }}
{{- $component = set $component "image" ( ($.Values.frontend).image | default ( print "docker.io/llamaindex/llamacloud-frontend:" .Chart.AppVersion ) ) }}
{{- $component = set $component "imagePullPolicy" ( ($.Values.frontend).imagePullPolicy | default "IfNotPresent" ) }}
{{- $component = set $component "port" 3000 }}
{{- $component | toYaml }}
{{- end }}

{{/*
Frontend Resources.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.frontend.resources" }}
requests:
  cpu: {{ (((.component).resources).requests).cpu | default "500m" }}
  memory: {{ (((.component).resources).requests).memory | default "512Mi" }}
  {{- with ((((.component).resources).requests)) }}{{- with (index . "ephemeral-storage") }}
  ephemeral-storage: {{ . }}
  {{- end }}{{- end }}
limits:
  cpu: {{ (((.component).resources).limits).cpu | default "1" }}
  memory: {{ (((.component).resources).limits).memory | default "1Gi" }}
  {{- with ((((.component).resources).limits)) }}{{- with (index . "ephemeral-storage") }}
  ephemeral-storage: {{ . }}
  {{- end }}{{- end }}
{{- end }}

{{/*
Frontend Liveness Probe.
*/}}
{{ define "llamacloud.component.frontend.livenessProbe" }}
httpGet:
  path: /api/healthz
  port: http
initialDelaySeconds: 30
periodSeconds: 10
timeoutSeconds: 5
failureThreshold: 30
{{- end }}

{{/*
Frontend Readiness Probe.
*/}}
{{ define "llamacloud.component.frontend.readinessProbe" }}
httpGet:
  path: /api/healthz
  port: http
initialDelaySeconds: {{ dig "readinessProbe" "initialDelaySeconds" 30 .component }}
periodSeconds: {{ dig "readinessProbe" "periodSeconds" 10 .component }}
timeoutSeconds: 5
failureThreshold: 30
{{- end }}

{{/*
Frontend Startup Probe.
*/}}
{{ define "llamacloud.component.frontend.startupProbe" }}
{{- include "llamacloud.httpStartupProbe" (dict "path" "/api/healthz" "initialDelaySeconds" (dig "startupProbe" "initialDelaySeconds" 30 .component) "periodSeconds" (dig "startupProbe" "periodSeconds" 15 .component)) }}
{{- end }}

{{/*
Frontend Environment Variables.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.frontend.env" }}
{{- if ((.root.Values.config).parseFormFieldDetection).enabled }}
- name: IS_PARSE_FORMS_ENABLED
  value: "true"
{{- end }}
{{- if (.component).extraEnvVariables }}
{{ toYaml (.component).extraEnvVariables }}
{{- end }}
{{- end }}

{{/*
Frontend Environment Variables from Secrets and ConfigMaps.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.frontend.envFrom" }}
{{- include "llamacloud.secrets.license" .root}}
- configMapRef:
    name: urls-config
- configMapRef:
    name: feature-config
{{- if (include "llamacloud.component.frontend.configMap" $) }}
- configMapRef:
    name: {{ .component.name }}
{{- end }}
{{- if (include "llamacloud.component.frontend.secret" $) }}
- secretRef:
    name: {{ .component.name }}
{{- end }}
{{- end }}

{{/*
Frontend Secret.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.frontend.secret" }}
{{- end }}

{{/*
Frontend ConfigMap.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.frontend.configMap" }}
HOSTNAME: 0.0.0.0
IS_INDEX_V1_ENABLED: "true"
{{- /* Self-hosted admins name the first organization and project themselves
       on /welcome rather than getting auto-created defaults. */}}
WELCOME_PAGE_MANUAL_SETUP: "true"
{{- /* Always emitted, empty included. NEXT_PUBLIC_REGION is frozen into the
       frontend image, so without this the UI offers MCP configuration pointing
       at the hosted server, which holds none of this deployment's data. Empty
       states that there is no MCP server here and hides those entry points. */}}
PUBLIC_MCP_URL: {{ (((.root.Values.config).mcp).publicUrl) | default "" | quote }}
{{- /* Comma-separated origins the browser fetches presigned document bytes
       from, for the CSP connect-src allow-list. Only needed where presigned
       URLs point straight at the object store: a deployment that routes them
       through /api/s3-proxy is already covered by the backend origin. */}}
{{- with (((.root.Values.config).frontend).storageBrowserOrigins) }}
PUBLIC_STORAGE_ORIGINS: {{ . | quote }}
{{- end }}
{{- /* Enforce the connect-src allow-list only once the browser's storage path
       is covered: /api/s3-proxy on the ingress host the frontend knows as
       PUBLIC_BACKEND_URL, or an origin storageOrigins() in csp.ts would keep
       (scheme-less or http(s)). Otherwise previews would be blocked. */}}
{{- $frontend := ((.root.Values.config).frontend) | default dict }}
{{- $storageOrigins := list }}
{{- range (splitList "," ($frontend.storageBrowserOrigins | default "")) }}
{{- $origin := trim . }}
{{- if and $origin (or (not (contains "://" $origin)) (hasPrefix "https://" $origin) (hasPrefix "http://" $origin)) }}
{{- $storageOrigins = append $storageOrigins $origin }}
{{- end }}
{{- end }}
{{- $s3proxyCovered := and (((((.root.Values.config).storageBuckets).s3proxy).enabled) | default false) (not (empty ((.root.Values.ingress).host))) }}
{{- $enforceConnectSrc := $frontend.enforceConnectSrc }}
{{- if kindIs "invalid" $enforceConnectSrc }}
{{- $enforceConnectSrc = or $s3proxyCovered (gt (len $storageOrigins) 0) }}
{{- end }}
CSP_ENFORCE_CONNECT_SRC: {{ $enforceConnectSrc | toString | quote }}
{{- /* Job retention the web app shows: JOB_RETENTION is CLEANUP_RETENTION, set only when
       jobCleanup.retention is, and JOB_RETENTION_<PRODUCT> is a product's own cleanup window,
       which wins over it. "0" means that cleanup is off and jobs don't expire. */}}
{{- $jobRetention := (((.root.Values.config).jobCleanup) | default dict).retention }}
{{- if not (kindIs "invalid" $jobRetention) }}
JOB_RETENTION: {{ $jobRetention | quote }}
{{- end }}
{{- range $window := (include "llamacloud.jobCleanup.productWindows" .root | fromJson).windows }}
JOB_RETENTION_{{ upper $window.product }}: {{ $window.window | quote }}
{{- end }}
{{- if (.root.Values.qdrant).enabled }}
BYOC_HAS_MANAGED_QDRANT: "true"
{{- end }}
{{- end }}

{{/*
Frontend Volume Mounts.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.frontend.volumeMounts" }}
- mountPath: /tmp
  name: tmp
- mountPath: /.next/cache
  name: nextjs-cache
- mountPath: /app/frontend/.next/cache
  name: local-nextjs-cache
{{- if (.component).volumeMounts }}
{{ toYaml (.component).volumeMounts }}
{{- end }}
{{- end }}

{{/*
Frontend Volumes.

Parameters:
- component: The component configuration in values.yaml
- root: $
*/}}
{{ define "llamacloud.component.frontend.volumes" }}
- emptyDir: {}
  name: tmp
- emptyDir: {}
  name: nextjs-cache
- emptyDir: {}
  name: local-nextjs-cache
{{- if (.component).volumes }}
{{ toYaml (.component).volumes }}
{{- end }}
{{- end }}