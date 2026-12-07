{{/* Couple every Python dispatcher's dial to the TypeScript worker role.
     Direct pod env also rolls the dispatchers when the toggle changes. */}}
{{- define "llamacloud.parseWorkflow.env" }}
{{- if ((.Values.config).parse).multiActivityWorkflowEnabled }}
- name: MULTI_ACTIVITY_WORKFLOW_PERCENTAGE
  value: "100"
{{- end }}
{{- end }}

{{/* Resolve a component's last explicit policy, preserving Kubernetes valueFrom and expansion. */}}
{{- define "llamacloud.parseWorkflow.versionPolicy" }}
{{- $var := .fallback }}
{{- range .extra }}
{{- if eq .name $var.name }}{{- $var = . }}{{- end }}
{{- end }}
{{- $dynamic := or (hasKey $var "valueFrom") (contains "$(" (toString ($var.value | default ""))) }}
{{- if not $dynamic }}{{- $var = dict "name" $var.name "value" (toString (eq (lower (toString $var.value)) "true")) }}{{- end }}
{{- dict "env" $var "dynamic" $dynamic | toYaml }}
{{- end }}

{{/* A worker can resolve pod-local variables and references only at runtime. Such deployments
     bypass the API result cache for character requests whose effective version depends on the pod. */}}
{{- define "llamacloud.parseWorkflow.extraEnv" }}
{{- $name := "LLAMAPARSE_DO_NOT_RETIRE_LEGACY_TIER_VERSIONS" }}
{{- $bypass := "JOB_IDEMPOTENCY_PARSE_RUNTIME_VERSION_SCOPE" }}
{{- $workloads := .root.Values.temporalWorkloads }}
{{- $main := include "llamacloud.parseWorkflow.versionPolicy" (dict "extra" $workloads.llamaParse.extraEnvVariables "fallback" (dict "name" $name "value" "true")) | fromYaml }}
{{- $quarantine := $main }}
{{- if .root.Values.config.parse.quarantineWorkerEnabled }}
{{- $quarantine = include "llamacloud.parseWorkflow.versionPolicy" (dict "extra" $workloads.llamaParseQuarantine.extraEnvVariables "fallback" $main.env) | fromYaml }}
{{- end }}
{{- $extras := list }}
{{- range .component.extraEnvVariables }}
{{- if and (ne .name $name) (ne .name $bypass) }}{{- $extras = append $extras . }}{{- end }}
{{- end }}
{{- if eq .component.prefix "llamacloud.component.temporal.llamaParse" }}
{{- $policy := ternary $quarantine $main (eq .component.workerRole "quarantine") }}
{{- $extras = append $extras $policy.env }}
{{- else if $main.dynamic }}
{{- $extras = append $extras (dict "name" $bypass "value" "main") }}
{{- else }}
{{- $extras = append $extras $main.env }}
{{- if or $quarantine.dynamic (not (deepEqual $main.env $quarantine.env)) }}
{{- $extras = append $extras (dict "name" $bypass "value" "quarantine") }}
{{- end }}
{{- end }}
{{ toYaml $extras }}
{{- end }}
