# CHANGELOG

## [0.14.5] - 2026-12-21

Chart-only release. Images are unchanged at `0.14.4`.

### Platform
- **[Fix]** Component Deployments now omit `spec.replicas` when `replicas` is `null` instead of rendering `replicas: null`, preventing Helm 4 Server-Side Apply field-ownership conflicts with `kube-controller-manager` when an HPA scales the Deployment (including `temporalWorkloads.llamaParse.autoscaling.enabled: true`). Explicit `replicas` values (including `0`) are unchanged.

## [0.14.4] - 2026-12-18

### Platform
- **[Security]** Security updates
- **[Feature]** `license.provider: awsLicenseManager` takes the license from AWS License Manager for deployments bought through an AWS Marketplace contract and installed from the LlamaCloud AWS Marketplace AMI: no license key is set. The backend checks AWS's signature on the EC2 instance identity and on a License Manager token, and needs `license-manager:ListReceivedLicenses`, `CreateToken`, `GetAccessToken` and `DeleteToken`. See "License from AWS Marketplace" in the chart README. The default, `jwt`, is unchanged.

### Index
- **[Feature]** `config.directoryPaging.enabled` (off by default) pages directory sync, ingest and export plans through object storage, so a folder with too many files for one Temporal payload no longer fails. Turn it on only when every chart version you might roll back to is `0.11.0` or later. A change takes effect when the backend and `temporal-jobs-worker` pods restart; runs that already started paged finish paged after it is turned off. `config.directoryPaging.inlinePlanMaxBytes` sets the largest ingest plan an unpaged run carries.
- **[Improvement]** A sync that fails on a folder too large for an unpaged run now reports "This folder's file list is too large to process in one step; ask your administrator to enable directory paging." instead of naming an environment variable.

## [0.14.3] - 2026-12-16

### Platform
- **[Fix]** Job history pages now show the retention this install configures (`config.jobCleanup.retention`, or a product's `retentionDays`) instead of a fixed 48 hours.

### Parse
- **[Improvement]** OCR language detection (`config.parse.ocrLanguageDetectionEnabled`) is now on by default. Fast, Cost Effective and Agentic jobs with OCR on that set no language detect each page's script and read it with the matching OCR language model, so non-Latin scans no longer need a language set. Set `config.parse.ocrLanguageDetectionEnabled: false` to keep reading every page in the job's language.

## [0.14.2] - 2026-12-11

### Platform
- **[Security]** Security updates
- **[Improvement]** Startup and readiness probe timings are now configurable under `frontend`, `backend`, `temporalWorkloads.llamaParse`, `temporalWorkloads.llamaParseQuarantine`, and `temporalWorkloads.workers.temporal-jobs-worker` (`startupProbe` / `readinessProbe` `initialDelaySeconds` and `periodSeconds`; defaults unchanged).

## [0.14.1] - 2026-12-10

### Platform
- **[Security]** Security updates
- **[Improvement]** The Bifrost subchart moves from chart `2.1.52` to `2.1.53` (image unchanged). The new chart's cluster-wide license-check ClusterRole is off (`bifrost-subchart.rbac.licenseCheck.create: false`); it only serves Bifrost Enterprise licenses.
- **[Improvement]** Upgraded the bundled Temporal subchart to `~1.9.0` (Temporal server and admin-tools `1.32.3`, Web UI `2.59.0`, with no PostgreSQL schema changes). If your values pin `temporal-subchart.server.image.tag` or `temporal-subchart.admintools.image.tag`, update them to `1.32.3`.
- **[Improvement]** Added default CPU and memory requests to the Temporal hook Jobs and `helm test` pod. Override with `config.temporal.searchAttributesJob.resources`, `config.temporal.jobCleanup.resources`, `temporal-subchart.schema.resources`, and `temporal-subchart.test.resources`.
- **[Improvement]** The pre-upgrade Temporal cleanup hook now uses `registry.k8s.io/kubectl:v1.36.8` (digest-pinned, non-root) instead of `bitnami/kubectl`. If you mirror images, mirror `registry.k8s.io/kubectl` and point `config.temporal.jobCleanup.image` at it.
- **[Feature]** `config.parseModels.allInOne: true` now also consolidates `config.parseFormFieldDetection` into the `llamacloud-parse-models` Deployment. Set `config.parseModels.gpu: true` if `config.parseFormFieldDetection.gpu` is `true`. `VLLM_API_KEY` cannot be set on `llamaParseModels` or absorbed workloads when form-field detection is enabled.
- **[Improvement]** Requests for `anthropic-sonnet-4.5` now route to Claude Sonnet 4.6 across Anthropic, AWS Bedrock, and Vertex AI following Anthropic's retirement of Sonnet 4.5, and `config.llms.awsBedrock.sonnet4_5ModelVersionName` now defaults to `anthropic.claude-sonnet-4-6`. If your values pin `sonnet4_5ModelVersionName` to a retired Sonnet 4.5 ID, update it to a Sonnet 4.6 model ID.
- **[Removal]** Removed the legacy `/api/v1/beta/batch-processing` endpoints. Use `/api/v2/batches` instead.

### Parse
- **[Fix]** Fixed Fast-tier `.pptx` jobs failing during LibreOffice conversion on decks that need XML repair.

## [0.14.0] - 2026-12-07

### Breaking Changes
- **[Breaking]** Removed deprecated chart compatibility aliases and retired no-op keys: `config.parseLayoutDetectionV3`, `llamaParseLayoutDetectionApiV3`, `config.parse.concurrency.layoutExtractionV2Concurrency`, `config.parse.concurrency.layoutExtractionV3Concurrency`, `jobsService`, `config.extraction.multimodalModel`, and the retired Bedrock keys (`config.llms.awsBedrock.sonnet3_7ModelVersionName`, `sonnet4_0ModelVersionName`, `haiku3_5ModelVersionName`). Use `config.parseLayoutDetection`, `llamaParseLayoutDetectionApi`, and `config.parse.concurrency.layoutExtractionConcurrency` instead (Deployment and Service name is `llamacloud-layout`), and delete the removed keys from your values file before upgrading.
- **[Breaking]** Removed the standalone usage service (`llamacloud-telemetry`) and its Service, ServiceAccount, autoscaler, PodDisruptionBudget, and ServiceMonitor. Remove the top-level `usage` block from your values file before upgrading (the chart schema now rejects it), along with any external autoscalers, monitors, scripts, or IAM permissions targeting `llamacloud-telemetry`. For a zero-downtime upgrade from `0.12.0` or `0.13.0`, first add `- {name: USAGE_CLIENT_MODE, value: "direct"}` to `backend.extraEnvVariables` and each worker's `extraEnvVariables` under `temporalWorkloads.workers`, wait for those pods to roll, then upgrade to `0.14.0` (after which `USAGE_CLIENT_MODE` can be removed).

### Platform
- **[Security]** Security updates
- **[Feature]** `config.parseModels.allInOne: true` (off by default) consolidates enabled OCR and layout serving into a single `llamacloud-parse-models` Deployment instead of separate OCR and layout Deployments (form-field detection stays separate). Requires at least one of `config.parseOcr.enabled` or `config.parseLayoutDetection.enabled`. Configure GPU acceleration with `config.parseModels.gpu` and workload settings under `llamaParseModels`.
- **[Feature]** GitHub can be enabled as a Files connector by adding `github:api_key` to `config.connectors.enabledAuthTypes` (off by default).
- **[Improvement]** The optional Bifrost gateway moves from `v2.4.0` to `v2.8.0`. No values change is needed. See the [upgrade notes](./docs/bifrost/README.md#upgrading-to-bifrost-v28).
- **[Fix]** Upgrades preserve the existing OIDC session key (`SESSION_SECRET_KEY` in `oidc-secret`) instead of generating a new one, so users stay signed in across `helm upgrade`.
- **[Fix]** Raised the OCR container startup probe window from 85s to 480s so cold GPU nodes can finish loading models without restarting.
- **[Deprecation]** `GET /api/v1/projects` is deprecated and returns HTTP 400 when accessible projects exceed the default limit of 5,000. Use paginated `GET /api/v2/projects` instead.

### Parse
- **[Feature]** Per-project and optional shared Parse page concurrency limits under `config.parse.pageSemaphore` (applies when `config.parse.multiActivityWorkflowEnabled` is `true`). `config.parse.ocriaCapacityRetryBudgetMs` sets the retry wait budget in milliseconds when OCRia endpoints are at capacity (`0` disables capacity retries).
- **[Feature]** `config.parse.ocrLanguageDetectionEnabled: true` (off by default) detects each page's script and selects the matching OCR language model when OCR is enabled and no OCR language is specified.

### Extract
- **[Improvement]** `latest`, `2`, and `2.6` now select `2.6.6` (`2026-12-01`, Turbo unchanged), which uses updated default models when configured under `config.llms.providerConfigs` and falls back to existing `2.6.5` models otherwise. Pin the previous version to keep its output.

## [0.13.0] - 2026-11-24

### Breaking Changes
- **[Breaking]** The default S3Proxy image is now `4.1.1`, pinned by digest. It changes how S3Proxy starts and handles some requests:
  - With `JCLOUDS_PROVIDER: "google-cloud-storage"`, set `JCLOUDS_IDENTITY` to your Google Cloud project ID and `JCLOUDS_CREDENTIAL` to the service account's JSON key. The previous image took the service account's email and PEM private key. With those, S3Proxy now exits at startup with `Failed to initialize GCS credentials`.
  - `JCLOUDS_PROVIDER: "azureblob"` runs the same Azure SDK backend as `azureblob-sdk`. With either Azure provider, S3Proxy exits at startup when `JCLOUDS_ENDPOINT` is unset, so set it to `https://<storage-account>.blob.core.windows.net`. With `azureblob`, the previous image started without it and failed every request.
  - A PUT with `Content-Type: application/x-www-form-urlencoded` no longer stores the body as sent. Text up to 200,000 bytes is stored empty on the filesystem backend and fails with HTTP 500 on Azure, unless it holds a malformed `%` escape. Other bodies, including any binary file such as a PDF, fail with HTTP 400. `curl --data-binary` sends this type unless you pass another with `-H`. The LlamaCloud web app doesn't send it.
  - The filesystem backend exits at startup when neither `JCLOUDS_FILESYSTEM_BASEDIR` nor its parent exists, which the previous image tolerated. Point it at a directory whose parent exists, such as `/data`.
  - The image has no `curl` or `wget`, so a probe that runs them inside the container fails. The chart's own probe uses bash.
  - S3Proxy sizes its Java heap at 75% of the container's memory limit, up from 25%. Under heavy Parse upload load, that ran the `1Gi` sidecar out of memory. The chart now sets `S3PROXY_JAVA_OPTS` to `-XX:MaxRAMPercentage=50` and raises the sidecar's default memory limit to `2Gi`. If you set `config.storageBuckets.s3proxy.resources`, give it a memory limit of `2Gi` or more. A `S3PROXY_JAVA_OPTS` under `config.storageBuckets.s3proxy.config` replaces the chart's value, so include `-XX:MaxRAMPercentage=50` or an `-Xmx` in it, or the heap goes back to 75%.

### Platform
- **[Feature]** OCR and layout run on NVIDIA Blackwell GPUs (B200, B300, RTX PRO 6000).
- **[Fix]** The optional Bifrost gateway moves from `v2.3.2` to `v2.4.0`, which fixes Decisions API calls to Azure OpenAI. No values change is needed. See the [upgrade notes](./docs/bifrost/README.md#upgrading-to-bifrost-v24).

## [0.12.0] - 2026-11-16

### Breaking Changes
- **[Breaking]** Removed the jobs service. The chart no longer renders the `llamacloud-operator` Deployment or its Service, ServiceAccount, autoscaler, PodDisruptionBudget and ServiceMonitor. Upgrade from `0.11.4` or later to avoid failed job calls while older pods roll. Remove anything outside the chart that targets `llamacloud-operator`, such as KEDA ScaledObjects, monitors, deploy scripts or cloud permissions on its ServiceAccount. `jobsService` values are ignored, and you can delete that block.

### Platform
- **[Security]** Security updates
- **[Security]** The S3Proxy sidecar listens on `127.0.0.1` only. No values change is needed. The chart ignores `S3PROXY_ENDPOINT` under `config.storageBuckets.s3proxy.config`, so you can delete it. With `nativeSidecar: true`, a custom S3Proxy `image` must include `bash`. See [S3Proxy setup](./docs/s3-proxy-setup.md).
- **[Feature]** Opt-in verified TLS to your datastores: `postgresql.sslMode` and `postgresql.sslRootCert`, `redis.sslCheckHostname` and `redis.sslCaCert`, and `temporal.tls`. All are off by default. A bundled Temporal needs its own `sql.tls` setting, and the chart refuses to render when it is weaker than `postgresql.sslMode`. See [Verified TLS to PostgreSQL, Redis and Temporal](./docs/datastore-tls.md).
- **[Feature]** `fips.enabled: true` runs the OCR and layout servers in FIPS 140-3 mode. It is off by default.
- **[Fix]** A member can hold a different role on each project.
- **[Fix]** The bundled Temporal frontend accepts up to 2400 concurrent long polls per namespace, up from 1200, so large parse fleets no longer back up their task queues.
- **[Fix]** The **Add connection** dialog offers exactly the connectors listed in `config.connectors.enabledAuthTypes` whose keys are set, including Confluence and Jira.
- **[Fix]** The chart's PodDisruptionBudgets set `unhealthyPodEvictionPolicy: AlwaysAllow`, so a node drain can evict a pod that is not Ready.

### Parse
- **[Improvement]** `latest` moves to `2026-11-12` on Fast, `2026-11-09` on Cost Effective and Agentic, and `2026-11-11` on Agentic Plus. They need no new models. Pin the previous version to keep its output.

### Extract
- **[Improvement]** Max effort is available on every install and no longer needs `IS_EXTRACT_EFFORT_MAX_ENABLED`. It needs the same `config.llms.providerConfigs` entries as Agentic Plus `latest`.
- **[Feature]** `config.llms.customerPaysProviders: true` bills Max effort at the Agentic Plus page price, for installs whose model providers bill your own accounts. It is off by default.

### Split
- **[Improvement]** `latest` is `1.2.0`, with the same model as `1.1.1`. A `config.llms.modelPolicy` key such as `split/*/1.1` does not match `1.2.0`, so use `split/**` or add `split/*/1.2`.

### Index
- **[Fix]** `custom_filters` on retrieval match document metadata when the index is stored in PostgreSQL.

### Split
- **[Improvement]** `latest` is now `1.2.0`, on the same model as `1.1.1` (`openai-gpt-6-luna`). It classifies pages in batches, then re-checks the first page of each new document on its own. A `config.llms.modelPolicy` key for `split/*/1.1` doesn't apply to it; use `split/*/1.2` or `split/**`.

## [0.11.4] - 2026-11-09

### Platform
- **[Security]** Security updates
- **[Feature]** S3Proxy can authenticate to Azure Blob Storage with Microsoft Entra Workload ID instead of an account key. Set `config.storageBuckets.s3proxy.azureWorkloadIdentity.enabled: true` and `clientId`, use `JCLOUDS_PROVIDER: "azureblob-sdk"`, and leave `JCLOUDS_CREDENTIAL` unset. See [S3Proxy setup](./docs/s3-proxy-setup.md).
- **[Feature]** `config.temporal.schedulesStartPaused: true` creates Temporal schedules paused, for a standby blue/green install that shares the database with the live one. Its scheduled sweeps stay off until you unpause them (`temporal schedule toggle --unpause`). Schedules that already exist keep their pause state, so an unpaused schedule stays on through later upgrades.
- **[Improvement]** Job cleanup runs every 15 minutes and takes one retention window for every job type, `config.jobCleanup.retention` (for example `7d`, at least `1h`, or `"0"` to disable). With it unset, the previous windows stay in effect: Parse 30 days, Extract 14 days, Classify 14 days and Batch 30 days. The per-product `retentionDays` values still override it but are deprecated, and `batchSize` is ignored.
- **[Improvement]** The API and the Temporal job workers create, read and update job records in their own process, over the MongoDB and PostgreSQL connections they already have, and no longer call the `jobsService` Deployment. No values change is needed. The `jobsService` Deployment stays in this release, and a later release removes it.

### Parse
- **[Improvement]** Cost-effective and Agentic `latest` now run version `2026-11-05`, which can use `anthropic-haiku-5.5` and `openai-gpt-6-luna`. Register them under `config.llms.providerConfigs` to use them. Existing model configurations keep working.
- **[Improvement]** Agentic Plus `latest` now runs version `2026-11-07`, with better tables, charts and forms. It uses the same models as `2026-10-28`.
- **[Feature]** `granular_bboxes` accepts `"char"` on Agentic Plus. Each grounded word then carries its character boxes in `chars`.
- **[Improvement]** GPT-5.6 and later OpenAI models, including `openai-gpt-6-luna`, are called through the Responses API on OpenAI and Azure OpenAI. Azure deployments of these models must accept Responses API requests.

### Extract
- **[Improvement]** `latest`, `2` and `2.6` now select `2.6.3` (`2026-11-06`) on Cost Effective, Agentic, Agentic Plus and Agentic Max, with improved citation grounding. It uses the same models as `2.6.2`. Turbo stays on `2.6.2`.

### Split
- **[Improvement]** `latest` is now `1.1.1`. A page whose model call fails is retried on the next model registered for Split.
- **[Feature]** Version `1.0.1` is for deployments that only have Gemini models. Pin `version: "1.0.1"`. It tries `gemini-3.1-flash-lite`, then `gemini-3.5-flash`, then `gemini-2.5-flash`.

## [0.11.3] - 2026-10-30

### Parse
- **[Improvement]** Improved form fields, checkboxes and embedded-image coverage in Agentic Plus 2.0.45.

### Extract
- **[Improvement]** Improve extract 2.6 latency
- **[Feature]** Added Max effort to the public API and configuration exports where enabled.

### Infrastructure
- **[Feature]** `config.llms.modelPolicy` picks the models Split uses per version, for example `split/**` or `split/*/1.1`, using models registered under `config.llms.providerConfigs`. Leave it empty to keep each version's default model.

### Platform
- **[Breaking]** Upgraded the optional kube-prometheus-stack subchart (`monitoring.deploy: true`) from `85.0.3` to `92.14.1`: Prometheus Operator `v0.90.1` to `v0.94.2`, Prometheus `v3.11.3` to `v3.15.1`, Alertmanager `v0.32.1` to `v0.34.1`, the Grafana chart `12.3.2` to `14.1.0` (Grafana `13.2.4`, now distroless with a read-only root filesystem) and the kube-state-metrics chart `7.3.0` to `8.7.1`. Helm does not upgrade CRDs, so apply the Prometheus Operator `v0.94.2` CRDs before `helm upgrade`. Installs with `monitoring.deploy: false` are unaffected. See the [upgrade steps](./docs/monitoring/README.md#upgrading-the-bundled-kube-prometheus-stack).

## [0.11.2] - 2026-10-27

### Platform
- **[Improvement]** Upgraded the optional Bifrost gateway from `v2.2.1` / chart `2.1.42` to `v2.3.2` / chart `2.1.45`, built on Go 1.27.3 (CVE-2026-111943 in `crypto/x509`, plus the Go 1.27.2 `net/http` and `crypto/tls` fixes). Bifrost now refuses its management API, `/ws` and `/metrics` until dashboard auth or a setup token is configured: set `bifrost-subchart.bifrost.authConfig` or `bifrost-subchart.bifrost.setupToken`, or list paths in `bifrost-subchart.bifrost.client.whitelistedRoutes` (default `["/metrics"]`, which keeps the Bifrost ServiceMonitor scraping). Chat calls stay on Chat Completions, so LlamaCloud keeps getting `seed` and `logprobs`. See the [upgrade notes](./docs/bifrost/README.md#upgrading-to-bifrost-v23).

### Infrastructure
- **[Feature]** `config.llms.modelPolicy` picks the models Parse and Extract use per product, tier and version, for example `parse/agentic/**` or `extract/agentic/2.6`, using the models registered under `config.llms.providerConfigs`. Leave it empty to keep each product's default models. Changing it restarts the pods that read the provider configuration. The admin System Status page shows which model each released Extract version resolves to under the policy.

## [0.11.1] - 2026-10-21

### Parse
- **[Improvement]** OCR and layout detection run on a new, optimized serving layer with lower CPU, memory and GPU usage and higher throughput.

### Infrastructure
- **[Removal]** Bedrock routes for Claude Sonnet 3.7, Sonnet 4.0 and Haiku 3.5, which have reached end of life on Amazon Bedrock, are removed. The `config.llms.awsBedrock.sonnet3_7ModelVersionName`, `sonnet4_0ModelVersionName` and `haiku3_5ModelVersionName` values still validate and are ignored.

## [0.11.0] - 2026-10-13

### Breaking Changes
- **[Breaking]** Removed AMQP transport, RabbitMQ/Service Bus configuration and the legacy Parse/jobs worker Deployments. Upgrade through `0.10.0` and drain queued and in-flight AMQP jobs first. Remove `llamaParse`, `rabbitmq` and `jobsWorker` chart values, and move Parse worker settings to `temporalWorkloads.llamaParse`. Replace autoscalers using `/api/queue-statusz` (`410 Gone`) and monitors targeting the retired `llamacloud-parse` and `llamacloud-worker` Deployments. Index v1 APIs and MongoDB job records are unchanged.

### Platform
- **[Security]** The web app can now enforce its Content-Security-Policy `connect-src` allow-list, which limits the hosts a page may send data to. By default the chart enforces it only where the browser's storage path is covered: `config.storageBuckets.s3proxy.enabled` with `ingress.host` set, or `config.frontend.storageBrowserOrigins` listing the object-store origins. Other installs keep the open policy. Set `config.frontend.enforceConnectSrc` to `true` or `false` to choose explicitly, for example `false` if a browser request to a host outside the list is blocked after upgrading.
- **[Improvement]** **Files** replaces **File System** in the project sidebar and command palette. Existing folders and their files appear there unchanged, with no migration, and links to `/directories` forward to Files. Files adds a **Connections** tab for connector-synced folders, which needs the `config.connectors` settings from 0.10.0. Files offers only the connection types this install can create, meaning the type is listed in `enabledAuthTypes` and its keys are set (sign-in connections need the seal key and a token-vault key; key-based ones need a credential key). Other types show as unavailable, and existing connections stay listed. Folders fed by a legacy data source keep syncing under **Imports**, and now accept uploads, moves and deletes. **New folder** on the Files page no longer offers syncing from a data source: create such folders from the Index create flow, or use a connected folder (needs `config.connectors`).
- **[Improvement]** Redesigned Batch pages, now reachable from a **Batch** sidebar entry: the Batches list adds search and a step-by-step "New batch" flow, and a batch's page can cancel it and export a CSV report. The webhook settings dialog now offers the `batch.*` events. Existing batches show up as before, and no configuration change is needed. "New batch" runs on uploaded files or an existing folder, and no longer creates a folder that syncs from a data source: create that folder from the Index create flow, then pick it in "New batch". A batch's page now names its configuration and tier rather than listing every setting and the raw request: open the configuration to see them.
- **[Improvement]** Organization settings use the redesigned pages. The sidebar groups pages by organization and project, **Preferences** replaces **Platform > General** (the old URL still opens it), and Overview, Members, Usage, Webhooks and Activity Logs get new layouts. The Usage page leaves out the credit balance banner, since credits cannot be bought on a self-hosted install.

### Extract
- **[Feature]** Added Extract v2.6.
- **[Feature]** Extract v2.5 improves extraction of long lists, records spanning pages and scanned forms on Cost-effective, Agentic and Agentic Plus. It includes Advanced Citations for better grounding on Agentic and Agentic Plus.
- **[Improvement]** Uploading a spreadsheet (`.xlsx`, `.xlsm`, `.xltx`, `.xltm`, `.xls` or `.csv`) in the Extract playground now opens a **Reading This Spreadsheet** choice under **Advanced options**: read it as a document, one page per worksheet, or use Spreadsheet mode. Excel files also get a worksheet picker. The API supports Spreadsheet mode on Cost-effective, Agentic and Agentic Plus; Cost-effective and Agentic require v2.1 or later. Spreadsheet mode does not return citations or confidence scores.
- **[Improvement]** The Agentic Plus tier can now be selected in the Extract playground, where it was greyed out, and appears in the **New batch** flow's custom Extract settings, where it was missing. The API already accepted `tier: agentic_plus`.

### Parse
- **[Improvement]** The Parse playground now shows **Granular Boundary Boxes** (Line, Word, Cell) under **Output Options**, and the result viewer's **View options** gain a **Show all boxes** switch and a **Highlights** layer picker on jobs with bounding boxes. Line, Word and Cell layers appear for jobs that requested them. Boxes come from the page text layer or OCR, so scanned pages may have sparser word boxes. No configuration change is needed.

### Index
- **[Improvement]** The Index playground now shows the retrieval score of each retrieved text node (page screenshot nodes still show none). No configuration change is needed.

### Infrastructure
- **[Improvement]** Extract v2.5 uses newer OpenAI and Anthropic models. Review your `config.llms` model configuration before upgrading.
- **[Fix]** Fixed OCR Triton startup on FIPS-enabled hosts.

## [0.10.0] - 2026-09-22

### Platform
- **[Breaking]** Upgraded the optional Bifrost gateway from `v1.5.8` / chart `2.1.25` to `v2.2.1` / chart `2.1.42`, including the Gemini/Vertex Flash-Lite MINIMAL thinking fix. See the [upgrade notes](./docs/bifrost/README.md#upgrading-from-bifrost-v1x).
- **[Feature]** Job limits and index usage controls — bound how many jobs a project runs at the same time. For more details refer to documentation for `config.jobs.enableLimits`, `config.jobs.maxConcurrentJobsPerProject`, `config.jobs.maxJobsInExecutionPerJobType`, `config.jobs.maxDocumentIngestionJobsInExecution`, `config.jobs.maxIndexJobsInExecution`, `config.usageCaps.readFromRollup`, and `config.usageCaps.executionGateSkipCache`
- **[Breaking]** Index v1 always dispatches through Temporal, including explicit AMQP requests. The six `INDEX_V1_*_TEMPORAL_PERCENTAGE` settings are removed; remove overrides and verify Temporal worker capacity before upgrading. Keep legacy consumers until queued jobs finish. Pipeline APIs and MongoDB job records are unchanged.
- **[Breaking]** `temporal.disabled` has been removed; Temporal is now a hard requirement. Setting it made v1 parse and v1 index fall back to the RabbitMQ transport, which no longer reports Parse usage — those jobs would run and deliver output but bill nothing. The `INDEX_V1_*_TEMPORAL_PERCENTAGE` dials and `V1_PARSE_VIA_TEMPORAL_PERCENTAGE` are gone — the backend dispatches v1 index and v1 parse as workflows unconditionally. An upgrade fails with `additional properties 'disabled' not allowed` if your values file still sets the key: remove it, and make sure `temporal.deploy: true` or `temporal.host`/`temporal.port` point at a Temporal instance before upgrading.
- **[Feature]** Connector settings in the chart. `config.connectors.enabledAuthTypes` picks which integration/auth pairs the backend accepts. The default, shared by the "Add connection" dialog whose list is built into the frontend image, is Google Drive (OAuth and service account), SharePoint (OAuth and app registration) and S3. Before, an unset list offered every pair, Confluence included. New connections also need encryption keys: set `config.connectors.credentialsKmsKeyArn` / `tokenVaultKmsKeyArn`, or supply `CONNECTOR_MASTER_KEY` / `TOKEN_VAULT_MASTER_KEY` through `config.connectors.secret`, which also carries `CONNECTOR_AUTH_SEAL_KEY` for OAuth. Without them, creating a connection fails rather than storing the credential unencrypted. OAuth grants are held in the deployment's own token vault (the in-house broker), redirecting to `/credential-brokers/return` on `ingress.host`. Register that URL on your Entra or Google app. Existing connections are unaffected.
- **[Feature]** Optional MCP server, which serves agent clients against this deployment. Set `config.mcp.enabled` (default `false`) and `config.mcp.publicUrl` so the UI offers MCP client configuration. When `publicUrl` uses a different host from `ingress.host`, the chart adds an Ingress rule routing it to the `llamacloud-mcp` Service; DNS for that host must reach the same ingress, and `ingress.tlsSecretName` must cover both hostnames. While MCP is routed, the shared Ingress gets `proxy-read-timeout: "600"`, which you can override in `ingress.annotations`.
- **[Deprecation]** `rabbitmq.enabled` (still `true` by default) is deprecated, and `helm upgrade` prints a notice while it is on. v1 Parse now works with RabbitMQ off; only the legacy Pipelines surface still needs it. See `examples/profiles/no-rabbitmq.yaml` and [Migrating off RabbitMQ](https://developers.llamaindex.ai/llamaparse/self_hosting/configuration/db_and_queues/migrate-off-rabbitmq).
- **[Improvement]** Temporal server 1.31.2: the Temporal subchart moves to `~1.6.0` and the admin-tools image to `1.31.2`.
- **[Breaking]** When `temporal.deploy=true`, the Temporal pods now have default resource requests and memory limits. On a small cluster they can stay `Pending`, so check node capacity before upgrading. Numeric overrides such as `cpu: 1` are accepted.
- **[Breaking]** These env vars are no longer rendered: `MAX_QUEUE_CONCURRENCY` (`config.parse.maxQueueConcurrency` no longer has any effect), `LAYOUT_EXTRACTION_ENDPOINT` / `LAYOUT_EXTRACTION_V2_ENDPOINT`, `PARSE_PREMIUM`, `ALLOWED_INDEX` and `EVAL_OPENAI_API_KEY`. This only matters if something outside the chart reads them.

### Extract
- **[Breaking]** Extract v1 always dispatches through Temporal. `TEMPORAL_EXTRACT_ROLLOUT_PERCENT` no longer selects AMQP; remove the override and provision the Temporal jobs worker before upgrading. Keep the old worker running until queued AMQP jobs finish. The v1 API and job-record storage settings are unchanged.
- **[Breaking]** Extract's creation webhook is now sent as `extract.pending`, the documented name, instead of `extract.created`. Update any webhook consumer that matches on the old name.

### Parse
- **[Fix]** `config.parseLayoutDetection.gpu: false` now deploys the CPU Layout image; previously the CUDA image was pulled and ran on CPU.
- **[Feature]** In-cluster form field detection — a deployment that reaches no hosted detector can now run the form field detector itself. Set `config.parseFormFieldDetection.enabled` (default `false`, so an upgrade adds nothing until you ask for it) and, on a GPU node, `config.parseFormFieldDetection.gpu`. The chart deploys the `llamacloud-form-field-detection` service and publishes `FFDETR_ENDPOINT` to the parse workers, which reach it over cluster-internal networking with no credential; sizing for the new pod is in `system-requirements.yaml`. Leave `llamaParseFormFieldDetectionApi.image` empty to get the chart's own image, which uses the CPU build unless the GPU flag is set. The parse workers call the detector whenever `FFDETR_ENDPOINT` is set. Enabling the component also sets `FORM_BBOX_ATTRIBUTION=model_overlay`, which attaches an annotated screenshot of the detected regions to every form-page LLM call, so form pages cost more to parse. Set `FORM_BBOX_ATTRIBUTION` to `off` in `llamaParse.extraEnvVariables` / `temporalWorkloads.llamaParse.extraEnvVariables` to run the detector without it.

## [0.9.2] - 2026-08-27

### Platform
- **[Security]** Security updates
- **[Feature]** Usage caps — bound the credits an organization or project may consume per day or per month. New `config.usageCaps.enforcementMode` (`off` / `observe` / `enforce`, default `off`), `config.usageCaps.defaultDailyCredits`, and `config.usageCaps.defaultMonthlyCredits` set the deployment-wide default; global administrators override it for one organization — or cap a single project — from **Settings → Admin → Quota Management** using the new **Daily Usage Credits Limit** and **Monthly Usage Credits Limit** entries. Breaching a cap rejects job creation with HTTP 402. Off by default, so upgrading changes nothing until you set a mode and a credit value ([Usage Controls](https://developers.llamaindex.ai/llamaparse/self_hosting/configuration/usage-controls)).
- **[Improvement]** The per-project API rate limits under `config.rateLimits` are now documented alongside usage caps, including how a limit resolves from an organization override through the plan tier to the deployment-wide default ([Usage Controls](https://developers.llamaindex.ai/llamaparse/self_hosting/configuration/usage-controls)).
- **[Improvement]** The admin Quota Management page now finds an organization by name as well as by id, and splits what someone set deliberately (**Overrides**, including project-level caps) from the full effective list (**All Limits**).
- **[Improvement]** Postgres pooling controls and improvements
- **[Improvement]** Updated Viewer role; the old role is now Viewer (legacy)

### Extract
- **[Beta]** Native spreadsheet extraction is now available in beta — extract structured data from `.xlsx`, `.xls`, and `.csv` files ([Spreadsheet mode](https://developers.llamaindex.ai/llamaparse/extract/guides/configuring-extract/#spreadsheet-mode))

## [0.9.1] - 2026-08-20

### Platform
- **[Security]** Security updates

### Parse
- **[Feature]** Form handling — parsed forms are returned as structured fields on the job result ([`form.json` in the get parsing job API](https://developers.llamaindex.ai/reference/resources/parsing/methods/get/#(resource)%20parsing%20%3E%20(model)%20form%20%3E%20(schema)%20%3E%20(property)%20json))
- **[Feature]** Revision tracking ([Configuring Parse](https://developers.llamaindex.ai/llamaparse/parse/guides/configuring-parse/#revision-tracking))
- **[Improvement]** Scaling improvements
- **[Improvement]** Parse jobs submitted through the v1 API now run as Temporal workflows instead of RabbitMQ messages, matching the v2 API. Deployments that set `temporal.disabled: true` keep the RabbitMQ transport.

### Extract
- **[Feature]** Agentic Plus is now available, handling long-context documents and more complex extractions ([extraction tiers](https://developers.llamaindex.ai/llamaparse/extract/guides/options/#tiers))

### Index
- **[Improvement]** Improved Index v2 UI

### Verify
- **[Feature]** Verify is now available in preview

### LlamaSheets
- **[Improvement]** Stability improvements
- **[Removal]** LlamaSheets is no longer shown in self-hosted deployments

### Agents
- **[Fix]** The periodic deployment sweep now reaches the agents control plane, so idle deployments are suspended and deleted ones are fully torn down. After upgrading, the first sweep suspends any deployment idle for 3 days; it wakes on its next request. Set `llamaAgents.enabled: false` to disable the sweep.
- **[Feature]** New `llamaAgents.controlPlaneBackupEnabled` backs up the agents control plane on each sweep and prunes backups older than 30 days. It defaults to `llamaAgents.deploy`; turn it on for an external control plane only if this release owns it.

## [0.8.6] - 2026-07-21

### Platform
- **[Security]** Security updates
- **[Feature]** Usage metrics API - organization-scoped aggregation for billing and reporting


### Parse
- **[Feature]** Form parsing — extract form fields and tables from documents
- **[Feature]** Support for .log and TIFF files

### Extract
- **[Improvement]**  Turbo tier — a faster extraction option
- **[Feature]** Agentic Plus — a new agentic extraction mode with a visual planner
- **[Improvement]** Support for additional extraction models


### Edit
- **[Improvement]**  New capability - fill PDF forms automatically using AI-mapped templates and field detection

### App
- **[Improvement]** Dark mode



## [0.8.5] - 2026-07-07

### Platform
- **[Security]** Security updates
- **[Security]** Updated webhook signing security
- **[Feature]** Added usage tags (controlled by headers)
- **[Feature]** Added user metadata to parse jobs ([create parsing job API](https://developers.llamaindex.ai/reference/resources/parsing/methods/create/))

### Extract
- **[Improvement]** `target_pages` now preserves user specified page order

### Index
- **[Improvement]** Improvements to reranker model selection

### Parse
- **[Improvement]** Improved performance

## [0.8.4] - 2026-06-17

### Platform
- **[Security]** Security updates
- **[Feature]** Batch v2: Parse and Extract APIs
- **[Feature]** Added admin usage metric export UI and APIs: Located at settings/admin/usage-metrics
- **[Feature]** Added optional `config.defaultIndex` values for the platform-managed directory-index destinations: `config.defaultIndex.mongo.{uri,db,collection}` (document store) and `config.defaultIndex.turbopuffer.{apiKey,region,namespacePrefix}` (vector store), or `config.defaultIndex.secret` to reference an existing secret. When set, the rendered `default-index-secret` is mounted on the backend and the temporal jobs worker, enabling directory exports and index sync against the platform-managed destinations. When unset, behavior is unchanged.
- **[Removal]** Removed the Extract V2 model override env vars `LLAMA_EXTRACT_V2_AGENTIC_MODEL` and `LLAMA_EXTRACT_V2_COST_EFFECTIVE_MODEL`, and the unused `LLAMA_EXTRACT_MULTIMODAL_MODEL` (no longer rendered by the chart; the `config.extraction.multimodalModel` Helm value is now ignored). The default multimodal parse model is `openai-gpt-4-1` (`gemini-2.0-flash` was retired by Google on 2026-06-01). No action needed: Extract V2 still runs `openai-gpt-4-1` (agentic) and `openai-gpt-4-1-mini` (cost-effective) by default. Extract model availability is controlled by which `model_id` entries you register under `config.llms.providerConfigs` in your Helm values ([Centralized Provider Configuration](https://developers.llamaindex.ai/llamaparse/self_hosting/configuration/llm_integrations/centralized-config)); when an extract version prefers a model you haven't registered, it automatically falls back to a registered model in the same family (e.g. `openai-gpt-4-1-mini` → `openai-gpt-4-1-nano`).

### Parse
- **[Improvement]** Improved OCR throughput
- **[Feature]** Support for Gemini 3.1 flash-lite
- **[Feature]** Support for GPT-5.4
- **[Feature]** Support for specifying per-tier model fallbacks via config
- **[Improvement]** Improved heuristic table extraction

### Extract
- **[Feature]** New improved agentic version
- **[Feature]** Add dated version pinning

## [0.8.3] - 2026-06-04

### Helm
- **[Improvement]** Upgraded optional bifrost subchart default image tag to `v1.5.8` (only affects installs with `bifrost.deploy: true`)

### Platform
- **[Bug Fix]** API input validation fixes

### Parse
- **[Feature]** Add webhook output format

### Classify, Sheet
- **[Feature]** Add webhook integrations

## [0.8.2] - 2026-05-29

### Platform
- **[Security]** Security updates
- **[Feature]** Support large external payloads in queue system
- **[Feature]** Bump bifrost subchart from `~2.1.16` to `~2.1.21`. Enables airgapped deployments by exposing `bifrost-subchart.bifrost.framework.pricing.modelParametersUrl` (added in bifrost subchart 2.1.17), which lets operators point bifrost at locally-mounted pricing/model-parameters JSON via `file://` URLs without a sidecar mirror pod.
- **[Feature]** Bump default `bifrost-subchart.image.tag` from `v1.5.0` to `v1.5.8`. v1.5.0 does not support `file://` URLs for pricing data (boot fails with `unsupported protocol scheme "file"`); v1.5.8 does.

### Parse
- **[Improvement]** OCR improvements
- **[Improvement]** Scaling optimizations

## [0.8.1] - 2026-05-21

### Frontend
- Login redirect fixes and stability improvements

## [0.8.0] - 2026-05-16

### Platform
- **[Breaking]** New configurations for updated infrastructure
- **[Security]** Security updates
- **[Feature]** Support unique Portkey authentication schemes

### Parse
- **[Improvement]** Improved throughput capabilities
- **[Feature]** Granular quota controls

### Index
- **[Improvement]** Stability improvements


## [0.7.7] - 2026-04-29

### Platform
- **[Security]** Security updates

### Parse
- **[Feature]** Support for HEIC and HEIF image formats
- **[Improvement]** Improved large-document throughput
- **[Bug Fix]** Caching and image handling reliability

### Agents
- **[Feature]** MCP and skills setup in agent deployment panel


## [0.7.6] - 2026-04-28

### Platform
- **[Security]** Security updates
- **[Improvement]** Improved bucket telemetry and signing controls

### Parse
- **[Improvement]** Improved agentic plus capabilities
- **[Feature]** Support of GPT5.4 nano model

### Agents
- **[Feature]** Agent deployments are now optionally available in BYOC


## [0.7.5] - 2026-04-20

### Platform
- **[Security]** Security updates
- **[Feature]** Added gemini API improvements
- **[Feature]** Latency Charts added to settings
- **[Improvement]** Usage tracking improvements
- **[Improvement]** UI Updates

### Index (pipeline)
- **[Bug Fix]** Index V1 UI - restored with environment variable controls

### Parse
- **[Improvement]** Latency and quality improvements

### Extract
- **[Feature]** V2 API Release - Introducing streamlined tier controls

### Configuration
- **[Improvement]** Standardized configuration APIs across all products

### Agents
- **[Feature]** Added llama-agents support.


## [0.7.4] - 2026-03-27

### Platform
- **[Security]** Security updates

### Parse v2
- **[Improvement]** Latency and quality improvements

### Sheets
- **[Breaking]** Now requires Temporal
- **[Improvement]** Improved async concurrency

## [0.7.3] - 2026-03-12

### Platform
- **[Security]** Security updates

### Parse v2
- **[Improvement]** Scaling and stability improvements

### Extract v2 / Classify v2
- **[Beta]** Available in beta testing

## [0.7.2] - 2026-03-02

### Platform
- **[Security]** Security updates

### LlamaParse
- **[Feature]** New Parse fields available (markdown_full, text_full)
- **[New Release]** New Parse Versions released
- **[Improvement]** Improved image rotation handling

## [0.7.1] - 2026-02-16

### Platform
- **[Security]** Security updates
- **[Feature]** Centralized LLM configuration controls

### LlamaExtract
- **[Feature]** Add citations bounding boxes in the UI/API

## [0.7.0] - 2026-02-05

### Platform
- **[Security]** Security updates
- **[Docs]** Updated Temporal Integration instructions

### LlamaParse
- **[Feature]** Parsing V2 field updates (text_full)

## [0.6.3] - 2026-01-30

### Platform
- **[Feature]** Temporal queueing

### LlamaParse
- **[New Release]** Parse V2 UI and API Release
  - For more information, visit: https://www.llamaindex.ai/blog/announcing-new-llamacloud-sdks-and-parse-api-v2

### LlamaExtract
- **[Improvement]** Improved citation scalability — citations should work on much larger schemas/files without resulting in data loss
- **[Bug Fix]** Fixed bug in schema generation on pre-loaded files from history

### LlamaClassify
- **[Improvement]** Output partial results for multiple files in case of partial failures instead of failing the full batch

## [0.6.2] - 2025-12-31

### Index
- **[Bug Fix]** SharePoint bug fixes
- **[Stability]** Stability improvements

### LlamaParse
- **[New Release]** LlamaParse v2 is now available!
  - For more information, visit: https://www.llamaindex.ai/blog/introducing-llamaparse-v2-simpler-better-cheaper
- **[Feature]** Cost Optimizer: When toggling on Agentic or Agentic Plus tier, LlamaParse will automatically use Cost Effective on simpler pages

### Split API
- **[New Product]** Split API is now available in BYOC deployments
  - For documentation on how to enable, please reach out to support
  - API Reference: https://developers.llamaindex.ai/cloud-api-reference/category/split

## [0.6.1] - 2025-11-26

### LlamaSheets
- **[New Product]** LlamaSheets is now available. Turn messy spreadsheets into AI-ready data.
  - For more information, visit: https://www.llamaindex.ai/blog/announcing-llamasheets-turn-messy-spreadsheets-into-ai-ready-data-beta

### LlamaExtract
- **[Bug Fix]** Fixed citation generation for `PER_TABLE_ROW` extraction target
- **[Feature]** Added natural language schema editing capabilities

### Index
- **[Feature]** Added regex filter support for SharePoint Data Sources

### Platform
- **[Feature]** Usage Metric APIs are now available

## [0.6.0] - 2025-11-20

### Infrastructure
- **BREAKING**: New helm template introduced

### LlamaExtract
- **[Feature]** New extraction target (`PER_TABLE_ROW`) for tabular extraction available
- **[Bug Fix]** Fixed a bug where schema generation when configured to use OpenAI's GPT 4.1-mini was not working
- **[Bug Fix]** Fixed multiple bugs related to merging of field metadata (e.g. confidence scores) with the main extraction results on long files

## [0.5.11] - 2025-10-28

### Bug Fixes
- Fixed default frontend image tag

### Platform - Frontend
- Standardize CSP Policies

## [0.5.10] - 2025-10-27

### Index
- Indexing system status resolution improvements

### Platform
- Add Global Administrator Configurations

### Excel APIs
- Added Excel Spreadsheet APIs

## [0.5.9] - 2025-10-17

### Index
- Mitigate connection issues and address system segfaults when resolving network proxies

## [0.5.8] - 2025-10-10

### Index
- Indexing system status resolution improvements
- Added full error resolution in pipeline status https://api.cloud.llamaindex.ai/docs#/Pipelines/get_pipeline_status_api_v1_pipelines__pipeline_id__status_get

### Confluence Feature Fixes
- Various bug fixes and improvements

### Parse
- Sonnet 4.5 and GPT 5 support

### UI Rework
- User interface improvements and enhancements

### Core Logging
- Logging Structure has been updated
- Metadata may be attached as 'extra' fields

### Extract
- Internal improvement: More comprehensive merging of sub-extractions on large documents

## [0.5.7] - 2025-09-19

### Index
- Improved log handling
- Bug fixes: manually uploaded documents
- Clearer connection errors for all integrations

### Platform
- Improved API Key management UI and API

### Parse
- Round robin capabilities between model providers

## [0.5.6] - 2025-09-18

### Index
- Improved Logging in Confluence Connectors
- Support large Google Drive Files

### Parse
- Improved hallucination handling on empty pages

## [0.5.5] - 2025-09-10
### Index
- Added custom document status and sync to UI

### Parse
- Added Section/presenter comment extraction support in PPTX
- Added Parse Configuration UI and API

### Extract
- GPT 5 Support

### Infrastructure
- Keda Scaledobject support in charts

## [0.5.4] - 2025-09-04
### LlamaCloud Platform
- **Fixed Google Vertex AI Configuration**: Resolved environment variable inconsistency between Parse and backend services for Google Vertex AI credentials
    - Parse now supports `GOOGLE_VERTEX_AI_CREDENTIALS_JSON` environment variable for consistency with backend configuration
    - Maintains backward compatibility with `GOOGLE_APPLICATION_CREDENTIALS` (with deprecation warning)
- Added GPT-5 support in admin UI panel

### LlamaExtract
- Extract supports selection of parse (`parse_model`) and extract (`extract_model`) models for Multimodal/Premium modes. 
- Support for automatic schema generation in the UI. 

## [0.5.3] - 2025-08-19

### LlamaCloud Platform
- Azure Service Bus Integration: `.Values.rabbitmq.external.connectionString*`
- Webhook support for sending structured JSON output
    - Please refer to the [docs](https://docs.cloud.llamaindex.ai/general/webhooks) for more information.

### Index
- Stability improvements
- File name filter add the data source UI

### LlamaExtract
- Page quality is incorporated when computing confidence scores

## [0.5.2] - 2025-08-12

### LlamaCloud Platform
- Update SharePoint Data Source to detect file changes and update metadata.
- Add new Jira V2 Data Source with improved update detection.
- Upgrade API to Confluence to use RPC API to fix connectivity issues in self hosted deployments.

### Parse
- Added support for Azure OpenAI gpt-5, gpt-5-mini, and gpt-5-nano deployments.

### LlamaExtract
- Adds support for `pptx` format.
- Confidence scores now support files up to 100 pages long.
- Adds additional compatibility checks to the admin dashboard to better reflect Extract requirements.
- More settings available to configure for allowed files (size and pages):
  - `backend.config.llamaExtractMaxPages`
  - `backend.config.llamaExtractMaxFileSizeMb`

## [0.5.1] - 2025-07-31

### LlamaCloud Platform
- **Webhooks available**: Webhooks are now available in LlamaExtract and LlamaParse.
    - Please refer to the [docs](https://developers.llamaindex.ai/python/cloud/general/webhooks) for more information.
- Added support for Azure OpenAI Gpt 4.1, Gpt 4.1-mini, and Gpt 4.1-nano deployments.

### Index
- Added a `skip_failures` capability to the Confluence reader, allowing ingestion to continue even when some batches or pages fail with HTTP 5xx errors.

### LlamaExtract
- `high_resolution_mode` is now available in Multimodal/Premium modes.

### Infrastructure Changes
- Added support for configuring custom labels and annotations to `frontend` and `backend` k8s services
- Improved Helm Chart UX around configuring Redis
    - New fields: `.Values.global.config.external.redis.scheme` and `.Values.global.config.external.redis.db`
- Added official support for configuring Azure Managed Redis with Access Keys
    - For more information, please visit the [Configuring External Dependencies](https://docs.cloud.llamaindex.ai/self_hosting/configuration/dependencies) page in our public documentation.

### Breaking Changes
- **AWS Bedrock Models**: Users must add the `bedrock:InvokeModelWithResponseStream` role to their bedrock user before deploying this version.

## [0.5.0] - 2025-07-23

### LlamaCloud Platform
- **New Basic Auth Mode**: Added support for basic auth mode.
    - This is available via the `.Values.backend.config.basicAuth` field in the values.yaml file.
    - Please refer to the [docs](https://docs.cloud.llamaindex.ai/self_hosting/configuration/auth-modes) for more information.

### Infrastructure Changes
- Fixes a bug with the `.Values.llamaParse.config.awsBedrock.*` configurations.
- There is now first class support for mounting certificate authorities onto the frontend service.
    - Configuration is available via the `.Values.frontend.config.tls.*` field in the values.yaml file.

## [0.4.6] - 2025-07-21

### Deprecation Warning
- `.Values.global.config.mongodb.external.url` is now deprecated. Please use the available fields in `.Values.global.config.mongodb.external.*` to construct your MongoDB connection url.

### Infrastructure Changes
- This version introduces a new field in the values.yaml — `.Values.global.config.mongodb.external.scheme` — that gives users flexibility in which url scheme to configure.
    - Default: `mongodb`
    - Tip: To configure Azure CosmosDB, you can set this field to `mongodb+srv`
    - For more information, please refer to [the docs](https://docs.cloud.llamaindex.ai/self_hosting/configuration/dependencies#external-dependency-configuration-recommended)

### Jobs Worker
- **New BYOC Configuration Flags**: Added support for index controls
    - `defaultTransformDocumentTimeoutSeconds`: Default timeout for document transformation jobs (default: 240 seconds)
    - `transformEmbeddingCharLimit`: Character limit for transform embedding operations (default: 11,520,000 characters)
    - These flags are now configurable via Helm chart values and documented in self-hosting guides

## [0.4.5] - 2025-07-17

### LlamaParse
- **Enhanced Table Extraction**: `outline_table_extraction=True` now supports:
    - Table extraction from DOCX documents directly, even when not outlined
    - Table extraction from XLSX→PDF conversions without outlines
    - Better handling of side-by-side tables (recognized as separate tables instead of merged)
- **Improved Spatial Text Output**: Enhanced spatial text processing for better document understanding
- **Agent Parsing Improvements**:
    - `parse_with_agent_sonnet_4`: Better flow chart handling and added Bedrock support
    - `parse_with_agent_gemini_flash_2`: General performance improvements
- **Cross-Page Table Merging**: `merge_table_across_page=True` allows tables that continue across pages to be properly merged (works only when tables are extracted correctly)

### LlamaExtract
- **[Beta]** **Extraction Confidence Scores**: [Now available](https://docs.cloud.llamaindex.ai/llamaextract/features/options#advanced-optionsextensions) in Multimodal/Premium modes for short documents. Feature provides confidence metrics for extracted content.
    - Available in advanced options
    - Note: Currently in beta with slower performance; improvements incoming
- **[New]** **Page Range Support**: Extraction can now be limited to specific page ranges using formats like `1-8,11,13`

### LlamaCloud Platform
- **Improved SharePoint Processing**: V2 Data Source created by default for more robust and error-resistant SharePoint processing
- **[Retrieval]** **Unlimited File Retrieval**: Removed the 500 files limit for `files_via_metadata` retrieval - now supports limitless file operations
- **Enhanced Permissioning Model**: Internal table dependency changes for improved permission management (no external visibility impact)
    - Supports Create + Remove user permissions with Project/Org and Viewer/Admin scopes

## [0.4.4] - 2025-07-02

### LlamaParse
- Fix LlamaParse header/footer outputs
### LlamaCloud Platform
- [Index] Data-source security and reliability enhancements
- [Index] Improvements to job worker stability when ingesting large data-sources
- [Retrieval] Fix `files_via_content` retrieval for specific file types (e.g. `.txt` or `.md`)
### Helpful Notices
- The Azure OpenAI validations for the Admin UI are based on the new set of configurable enviornment variables.
    - Check out the [docs](https://docs.cloud.llamaindex.ai/self_hosting/configuration/azure-openai#connecting-to-azure-openai) for more information.
    - We will be deprecating the old set of [environment variables](https://docs.cloud.llamaindex.ai/self_hosting/configuration/azure-openai#helm-chart-configuration) in the near future.

## [0.4.3] - 2025-06-18

### LlamaParse
  - [Beta]: Layout Extraction API is available now for self-hosted LlamaParse!
    - This is run as a Kubernetes Deployment in your cluster. To enable this, you can set `.Values.llamaParseLayoutExtractionApi.enabled` to `true`.
    - Please refer to the [docs](https://docs.cloud.llamaindex.ai/llamaparse/features/layout_extraction) for more information
  - High-Res OCR is now available in the UI and API.
  - [Breaking Change]: The default LLM used in `parse_page_with_llm` is now `gpt-4.1`.
### LlamaCloud Platform
  - [Retrievals]: Page Figure Retrieval is now available. For more information, please refer to the [docs](https://docs.cloud.llamaindex.ai/llamacloud/retrieval/images#retrieving-page-figures)
  - [Platform]: Added RBAC capability for adding organization and project scoped roles
  - [Platform]: General usability improvements
### Infrastructure Changes
  - As mentioned above, we have updated the `values.yaml` to include the new `.Values.llamaParseLayoutExtractionApi` configuration.
  - Please reach out to support if you have any questions!

## [0.4.2] - 2025-06-04

- New `Admin` UI.
    - In an effort to make it easier to manage your LlamaCloud deployment, we've added a new `Admin` tab on the `Settings` page.
    - To start, we've added the ability to view your deployment's current LLM configurations and deployment feature availability matrices.
    - Note: The current implementation assumes that OpenAi and Azure OpenAi configs are the same in `.Values.backend.config.openAi*` and `.Values.llamaParse.config.openAi*`.
- Chat Playground
    - Added support for OpenAI 4.1, 4.1-nano, and 4.1-mini models
- LlamaParse
    - Added support for Google Vertex AI
        - `.Values.llamaParse.config.googleVertexAi.*`
    - General product improvements
- LlamaExtract
    - General product improvements
- Resolve a handful of package vulnerabilities

## [0.4.1] - 2025-05-28

- Minor UI bug fixes
- LlamaParse
    - Support for Anthropic Sonnet 4.0
    - General product improvements

## [0.4.0] - 2025-05-23

- LlamaParse
    - **New Parse UI v2 is now available!** We've make some updates to the ~look~ of our parse playground UI.
    - General improvements to parsing ux and performance
- LlamaExtract
    - General improvements to extraction performance
- Project level RBAC: You can now select assign member roles on a per project basis.

## [0.3.5] - 2025-05-16

- **Deprecation Warning**: In the near future, we will be deprecating the following in the `values.yaml` file:
    - `.Values.llamaParse.config.openAiApiKey.*`, `.Values.llamaParse.config.existingOpenAiApiKeySecretName`
    - `.Values.llamaParse.azureOpenAi.*`
    - `.Values.llamaParse.config.anthropicApiKey.*`, `.Values.llamaParse.config.existingAnthropicApiKeySecretName`
    - `.Values.llamaParse.config.geminiApiKey.*`, `.Values.llamaParse.config.existingGeminiApiKeySecretName`
    - `.Values.llamaParse.config.awsBedrock.*existingSecret*`
    - LLM configurations will be managed by the `jobsService` and configured at `.Values.llms.*`
- LlamaParse
    - Added support for specifying model version for AWS Bedrock
        - `.Values.llamaParse.config.awsBedrock.sonnet3_5ModelVersionName`
        - `.Values.llamaParse.config.awsBedrock.sonnet3_7ModelVersionName`
    - Added support for configuring multiple independency Azure OpenAI deployments. Please refer to the [docs](https://docs.cloud.llamaindex.ai/self_hosting/installation) for more information.
    - Better support of read-only (password-protected) documents
    - Improved table support for Anthropic Sonnet 3.7
- LlamaExtract
    - Premium mode is available for extraction from documents with complex tables/headers.
    - Schemas with large number of fields > 100 is supported.
    - **Note**: As mentioned previously, `.Values.backend.config.llamaExtractMultimodalModel` can be used to specify which multimodal model LlamaParse will use. LlamaExtract will pass the multimodal model name to Llamaparse's `parse_with_agent` (formerly Premium Mode).
- Fix index status resolution when using scheduled syncs
- Fix errors when processing screenshots during parsing
- Various UI bug fixes
- `autoscaling` is now enabled by default for `backend`, `jobsService`, `jobsWorker`, and `llamaParse` services

## [0.3.4] - 2025-05-13

- LlamaParse
    - Improved support for Japanese character encoding
    - Improved webhook error handling
    - Added Prometheus metrics (`llamaparse_ocr_done_total`, `llamaparse_ocr_pixels_total`, `llamaparse_pages_parsed_total`, `llamaparse_markdown_length_total`)
    - Improved spreadsheet parsing capabilities
- LlamaExtract
    - Citations! You can learn more about it in our docs [here](https://docs.cloud.llamaindex.ai/llamaextract/features/options)
    - New UI for extract JSON builer
    - New `invalidate_cache` option in Advanced Settings to purge the cache
    - New `.Values.backend.config.llamaExtractMultimodalModel` to configure which multimodal model to use (i.e. `gemini-2.0-flash-001`, `openai-gpt-4-1`, etc.)
- Improved error handling for high volume file ingestion syncs
- Improved Index status resolution
- New Integration UI for data source, data sink, and embedding model configuration
- (Beta): Batch mode API

## [0.3.3] - 2025-05-02

- LlamaParse:
    - Improved parsing support for CJK encoding across various file types
    - Added support for autoModeConfigurationJSON
    - Support for GPT 4.1
- Added default rate limits to file upload API
- Stability improvements for data ingestion jobs
- Pipeline status resolution improvements
- Fixes for API usage of Chat API
- Include all job error details on UI by default

## [0.3.2] - 2025-04-21

- Improved LlamaExtract product capabilities
- LlamaCloud Index
    - Improvements to Confluence Data Source
    - Postgres Data Sink now supports HNSW by default

## [0.3.1] - 2025-04-17

- Improved Index feature stability
- Improved Sharepoint data source ingestion scalability and configuration options
- Improved resource utilization for entire LlamaCloud deployment
- Fixed regression in sign-in flow when port-forwarding
- Added ability to configure concurrency settings
    - JobsWorker concurrency settings can be found at `.Values.jobsWorker.config`
    - Global LlamaParse worker throughput can be configured with `.Values.llamaParse.config.maxQueueConcurrency`
        - The higher this value, the more resources each LlamaParse worker will require
        - The default value is the same as previous versions. We will lower the default in future releases.
- New Metrics
    - Added Promtheus metrics for LlamaExtract
    - Added new metrics for LlamaParse
- Fixed HorizontalPodAutoscaler definition for frontend and backend services
- Fixed `.Values.llamaParse.config.extistingOpenAiApiKeySecretName` usage in LlamaParse deployment

## [0.3.0] - 2025-04-03

- LlamaExtract is now available in BYOC deployments!
    - For instructions on how to upgrade to this version and enable LlamaExtract, please refer to this [guide](docs/llamaextract.md)
    - For more information, please visit our [LlamaExtract docs](https://docs.cloud.llamaindex.ai/llamaextract/getting_started)

## [0.2.0] - 2025-04-02

- Add monitoring support for LlamaCloud
    - Added ServiceMonitor support
        - Metrics can be scraped for `backend`, `jobsService`, `jobsWorker`, `llamaParse`, and `llamaParseOcr` services
            - `.Values.<service>.metrics.serviceMonitor.enabled`
    - Added PrometheusRules support
        - PrometheusRules can be created for `backend` and `llamaParse` services
            - `.Values.<service>.metrics.rules.enabled`
    - Basic Grafana dashboards are available at [./charts/llamacloud/docs/monitoring](docs/monitoring)
    - Docs availabe at [./charts/llamacloud/docs/monitoring](docs/monitoring)
- Add `.Values.ingress.create` to control the creation of an ingress resource

## [0.1.58] - 2025-03-27

- Confluence improvements:
    - Fix bad caching for Permissions
    - Upsert should create v2 readers
    - Page restricted shouldn’t be indexes
- Reranker Configurability for Composite Retrieval
- Retries on requests to Cohere reranker

## [0.1.57] - 2025-03-25

- Added a new disposable composite retrieval endpoint.
- Introduced `AZURE_OPENAI_GPT_4O_DEPLOYMENT_NAME` (for playground) and `AZURE_OPENAI_GPT_4O_MINI_DEPLOYMENT_NAME` (for llamaparse) environment variables.
- Made Confluence requests per minute configurable via `DEFAULT_CONFLUENCE_REQUESTS_PER_MINUTE`, defaulting to 60.

## [0.1.56] - 2025-03-18

- Azure OpenAI Composite Retrieval support

## [0.1.55] - 2025-03-14

- Azure OpenAI environment variable fixes

## [0.1.54] - 2025-03-13

- Connector UI fixes

## [0.1.53] - 2025-03-12

- Parse logs cleanup
- Frontend fix for Copy Pipeline button

## [0.1.52] - 2025-03-11

- Minor connector bug fix

## [0.1.51] - 2025-03-11

- Connector bug fixes

## [0.1.50] - 2025-03-11

- Improved connector support for API data sources
- Parsing related fonts fixes

## [0.1.49] - 2025-03-08

- Minor bug fixes

## [0.1.48] - 2025-03-07

- Enable more API data sources
- Minor UI fixes

## [0.1.47] - 2025-03-06

- Scalability improvements for specific API based data-sources
- Bug fixes

## [0.1.41] - 2025-01-02

- Allow configurability of Mongo Connection limits via `MONGODB_CONNECTION_MAX_POOL_SIZE` environment variable.

## [0.1.40] - 2024-12-19

- One more frontend login bug fix

## [0.1.39] - 2024-12-18

- One more frontend login bug fix

## [0.1.38] - 2024-12-17

- Frontend bug fix for BYOC login

## [0.1.37] - 2024-12-10

- Add perform_setup flag for postgres data sinks
- Enable integrations management by defualt for helm chart deployments
