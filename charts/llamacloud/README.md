# LlamaCloud Helm Chart

The Helm Chart for installing LlamaCloud in Kubernetes. Deplying Self-Hosted LlamaCloud on your own infrastructure enables you to build data-intensive AI applications in your own [virtual](https://aws.amazon.com/vpc/) [private](https://azure.microsoft.com/en-us/free/hybrid-cloud/search/) [cloud](https://cloud.google.com/vpc?hl=en) while meeting your data privacy and compliance requirements.

## Quick Start

```sh
# Add the LlamaIndex Helm Chart Repository
helm repo add llamaindex https://run-llama.github.io/helm-charts

# (Optional) Update repo information
helm repo update

# Install the basic version of the chart
helm install my-llamacloud-release llamaindex/llamacloud
```

## Prerequisites

- Kubernetes `>=1.28.0`
    - We are largely aligned with the versions supported in [EKS](https://endoflife.date/amazon-eks), [AKS](https://learn.microsoft.com/en-us/azure/aks/supported-kubernetes-versions?tabs=azure-cli), and [GKE](https://cloud.google.com/kubernetes-engine/versioning).
- Helm v3.14+ or v4.x [(Docs)](https://helm.sh/docs/)
- LlamaCloud Images - [(Docker Hub Repository)](https://hub.docker.com/u/llamaindex)
    - By default, this chart uses public images for all LlamaCloud specific services and its dependencies.
- LlamaCloud License Key

## Hardware Requirements

The authoritative, machine-readable requirements for this chart version live in
[`system-requirements.yaml`](./system-requirements.yaml): platform minimums (Kubernetes/Helm
versions, CPU architecture, node OS), aggregate cluster capacity for a
default-values install, per-component resource defaults, and the conditions
under which GPU nodes are required. Tooling (the preinstall-check skill, future
CLI checks) reads that file — update it there, not here.

Warning #1: LlamaParse, LlamaIndex's proprietry document parser, can be a very resource intensive deployment to run, especially if you want to maximize performance.
Warning #2:The base cpu/memory requirements may increase if you are running containerized deployments of LlamaCloud dependencies. (More information in the following section)

## Configuring Dependencies

The LlamaCloud charts provide easy deployment options for the 3rd party dependencies that the platform requires. Each of the following dependencies can be enabled directly through the `values.yaml` file, or alternatively, you can supply your own `Secret` objects to provide the LlamaCloud deployments with the necessar credentials to those services.

- S3Proxy (Templates)
    - If enabled, we are deploying a containerized version of gaul's [s3proxy project](https://github.com/gaul/s3proxy).
    - If you wish to use a non-aws file store such as Azure Blob Storage, GCP Filestore, MinIO or another S3-compatible store, enable and configure the s3proxy deployment. It is also required on AWS when you authenticate with access keys rather than IRSA; on the IRSA path you do not need it. It is gated solely on `config.storageBuckets.s3proxy.enabled`; `config.storageBuckets.provider` does not switch it on or off. For more information, please refer to our docs.

### Optional Subcharts (BYOC)

The following dependencies are bundled as optional Helm subcharts and are **disabled by default**. Each is gated by a single boolean flag in `values.yaml`. Enable only the ones you need; configure each via its `*-subchart` pass-through key (see each subchart's upstream docs, linked in the table below, for the full value schema).

| Flag                                 | Subchart                                                                                                                       | Default | Purpose                                                                                                                                       |
| ------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------ | ------- | --------------------------------------------------------------------------------------------------------------------------------------------- |
| `temporal.deploy`                    | [temporal](https://github.com/temporalio/helm-charts)                                                                          | `false` | Workflow engine. Leave off and set `temporal.host/port` to use an external Temporal.                                                          |
| `llamaAgents.deploy`                 | [llama-agents](https://github.com/run-llama/llama-agents/tree/main/charts/llama-agents)                                        | `false` | Agent deployment control plane. CRDs must be pre-installed separately.                                                                        |
| `bifrost.deploy`                     | [bifrost](https://github.com/maximhq/bifrost)                                                                                  | `false` | LLM gateway. See [docs/bifrost/README.md](./docs/bifrost/README.md) for provider-key / encryption / persistence / dashboard auth setup.       |
| `monitoring.deploy`                  | [kube-prometheus-stack](https://github.com/prometheus-community/helm-charts/tree/main/charts/kube-prometheus-stack)            | `false` | Prometheus + Grafana + AlertManager + Prometheus Operator. See [docs/monitoring/README.md](./docs/monitoring/README.md) for the three install modes (bundled / BYO operator / standalone). |
| `monitoring.serviceMonitors.enabled` | _(in-chart templates)_                                                                                                         | `false` | Render `ServiceMonitor` objects for LlamaCloud services (and Bifrost, if `bifrost.deploy=true`). Independent from `monitoring.deploy` so a cluster with its own Prometheus Operator can still get them. |

## Documentation

We provide a couple of guides directly in the `docs` directory of this repository.

- [Bifrost (LLM gateway)](./docs/bifrost/README.md)
- [Monitoring](./docs/monitoring/README.md)
- [S3Proxy Setup](./docs/s3-proxy-setup.md)
- [PostgreSQL connection pooling](./docs/connection-pooling.md)
- [Verified TLS to PostgreSQL, Redis and Temporal](./docs/datastore-tls.md)

For more information about using this chart, visit the [Official LlamaCloud Documentation](https://llamaindex.ai).

## Managed inference

`config.managedInference` sends the install's inference calls and usage to the managed
inference gateway, so the install runs no GPU workloads and holds no model provider keys. Set
the gateway's private-link URL and its API key, or the name of an existing Secret that holds
the key under `MANAGED_INFERENCE_GATEWAY_API_KEY`:

```yaml
config:
  managedInference:
    url: https://<region>.inference.cloud.llamaindex.ai
    apiKey: <gateway API key>
```

With `url` set, the chart does the following:

- Points the parse worker's OCR, layout and form-field detection calls at the gateway's
  `/ocr`, `/ocr/non-granular`, `/layout/` and `/ffdetr/predict` routes, with the gateway key as
  the bearer. `config.parseOcr`, `config.parseLayoutDetection` and
  `config.parseFormFieldDetection` still decide which of these services Parse uses.
- Renders no in-cluster OCR, layout or form-field detection Deployment, Service or
  ServiceAccount.
- Gives the backend, Python Temporal workers and parse workers the
  gateway URL and key. Their model calls go to the gateway, and the install reports usage to it.
- Fails the render if `config.llms` configures a model provider (an API key, Secret, base URL,
  Azure deployment, Bedrock region or credential, or Vertex project, location or credential) or
  sets `config.llms.providerConfigs` or `config.llms.customerPaysProviders`. The error names each
  value to unset.

With `url` unset, the chart renders the same manifests as a chart without this setting.

## Parameters

### License Configuration

| Name             | Description                                       | Value                      |
| ---------------- | ------------------------------------------------- | -------------------------- |
| `license.key`    | License key for all components                    | `<input-license-key-here>` |
| `license.secret` | Name of the k8s secret to use for the license key | `""`                       |

### FIPS 140-3 Configuration

| Name           | Description                                                                                                                                                                                        | Value   |
| -------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------- |
| `fips.enabled` | Run supported components in FIPS 140-3 mode. Sets `GODEBUG=fips140=on` on the OCR and layout servers, which then report `"fips140": {"enabled": true}` on `/statusz` (OCR) and `/status` (layout). | `false` |

### Postgresql Configuration

| Name                                   | Description                                                                                                                                                                                                                                                                                    | Value    |
| -------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| `postgresql.host`                      | PostgreSQL host                                                                                                                                                                                                                                                                                | `""`     |
| `postgresql.port`                      | PostgreSQL port                                                                                                                                                                                                                                                                                | `5432`   |
| `postgresql.database`                  | PostgreSQL database                                                                                                                                                                                                                                                                            | `""`     |
| `postgresql.username`                  | PostgreSQL user                                                                                                                                                                                                                                                                                | `""`     |
| `postgresql.password`                  | PostgreSQL password                                                                                                                                                                                                                                                                            | `""`     |
| `postgresql.secret`                    | Name of the existing secret to use for PostgreSQL credentials                                                                                                                                                                                                                                  | `""`     |
| `postgresql.poolSize`                  | Persistent connections each pod keeps open to PostgreSQL. Leave null to use the application default of 10.                                                                                                                                                                                     | `nil`    |
| `postgresql.poolMaxOverflow`           | Additional connections each pod may open beyond poolSize under load. Leave null to use the application default of 10. Set 0 to cap each pod at poolSize.                                                                                                                                       | `nil`    |
| `postgresql.disablePreparedStatements` | Disable asyncpg server-side prepared statements. Required when this host is a transaction-mode pooler (PgBouncer 1.21+); leave false for a direct connection, where prepared statements are faster.                                                                                            | `false`  |
| `postgresql.sslMode`                   | TLS mode, with libpq `sslmode` semantics (disable, allow, prefer, require, verify-ca, verify-full). Empty keeps each driver's default (`prefer`).                                                                                                                                              | `""`     |
| `postgresql.sslRootCert.secretName`    | Secret holding the PEM CA bundle that signs the server certificate, mounted at `/etc/llamacloud/tls/postgresql/ca.crt`. Leave this and configMapName empty to trust the image's system CA store. Used by `verify-ca`, `verify-full` and `require` (which then verifies the CA, as libpq does). | `""`     |
| `postgresql.sslRootCert.configMapName` | ConfigMap holding the CA bundle, instead of a Secret. Set at most one of secretName and configMapName.                                                                                                                                                                                         | `""`     |
| `postgresql.sslRootCert.key`           | Key of the CA bundle in the Secret or ConfigMap                                                                                                                                                                                                                                                | `ca.crt` |

### MongoDB Configuration

| Name                  | Description                                                                                                                                                                                                                                                                  | Value     |
| --------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------- |
| `mongodb.enabled`     | Whether this deployment uses MongoDB. When false, no mongodb secret is rendered or mounted and MONGO_DISABLED=true is injected; features that require MongoDB (pipelines, v1 jobs, mongodb index export) return errors. Requires an app version with MONGO_DISABLED support. | `true`    |
| `mongodb.scheme`      | MongoDB connection scheme (i.e. mongodb, mongodb+srv)                                                                                                                                                                                                                        | `mongodb` |
| `mongodb.host`        | MongoDB host                                                                                                                                                                                                                                                                 | `""`      |
| `mongodb.port`        | MongoDB port                                                                                                                                                                                                                                                                 | `27017`   |
| `mongodb.username`    | MongoDB user                                                                                                                                                                                                                                                                 | `""`      |
| `mongodb.password`    | MongoDB password                                                                                                                                                                                                                                                             | `""`      |
| `mongodb.mongodb_url` | Full MongoDB connection URL                                                                                                                                                                                                                                                  | `""`      |
| `mongodb.secret`      | Name of the existing secret to use for MongoDB credentials                                                                                                                                                                                                                   | `""`      |

### Redis Configuration

| Name                            | Description                                                                                                                                                                                                           | Value    |
| ------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| `redis.host`                    | Redis host                                                                                                                                                                                                            | `""`     |
| `redis.port`                    | Redis port                                                                                                                                                                                                            | `6379`   |
| `redis.scheme`                  | Redis connection scheme (redis or rediss for SSL)                                                                                                                                                                     | `redis`  |
| `redis.username`                | Redis username (required for Redis 6.0+)                                                                                                                                                                              | `""`     |
| `redis.password`                | Redis password                                                                                                                                                                                                        | `""`     |
| `redis.db`                      | Redis database                                                                                                                                                                                                        | `0`      |
| `redis.secret`                  | Name of the existing secret to use for Redis credentials                                                                                                                                                              | `""`     |
| `redis.sslCheckHostname`        | Check that the Redis certificate names the host, in the backend and Python Temporal worker pods. Requires `rediss`.                                                                                                   | `false`  |
| `redis.sslCaCert.secretName`    | Secret holding a PEM CA bundle to verify Redis against, mounted at `/etc/llamacloud/tls/redis/ca.crt`. Empty uses the image's system CA store. Node components get it through NODE_EXTRA_CA_CERTS. Requires `rediss`. | `""`     |
| `redis.sslCaCert.configMapName` | ConfigMap holding the CA bundle, instead of a Secret                                                                                                                                                                  | `""`     |
| `redis.sslCaCert.key`           | Key of the CA bundle in the Secret or ConfigMap                                                                                                                                                                       | `ca.crt` |

### Optional QDRANT Data-Sink configuration

| Name             | Description                                                 | Value   |
| ---------------- | ----------------------------------------------------------- | ------- |
| `qdrant.enabled` | Enable QDRANT Data-Sink for backend                         | `false` |
| `qdrant.url`     | QDRANT Data-Sink host                                       | `""`    |
| `qdrant.apiKey`  | QDRANT Data-Sink API key                                    | `""`    |
| `qdrant.secret`  | Name of the existing secret to use for the QDRANT Data-Sink | `""`    |

### Temporal configuration (required) - either deploy Temporal as a subchart or connect to an external Temporal instance

| Name                                 | Description                                                                                                                                        | Value     |
| ------------------------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------- | --------- |
| `temporal.deploy`                    | Deploy Temporal as a subchart (if false, use external Temporal)                                                                                    | `false`   |
| `temporal.host`                      | Temporal host (ignored when deploy is true, auto-configured to subchart)                                                                           | `""`      |
| `temporal.port`                      | Temporal port (ignored when deploy is true, auto-configured to subchart)                                                                           | `7233`    |
| `temporal.tls.enabled`               | Connect to the Temporal frontend over TLS. With no caCert, the image's system CA store verifies it.                                                | `false`   |
| `temporal.tls.serverName`            | Name to verify the frontend certificate against, when it differs from temporal.host                                                                | `""`      |
| `temporal.tls.caCert.secretName`     | Secret holding the PEM CA bundle that signs the frontend certificate, mounted at `/etc/llamacloud/tls/temporal/ca.crt`                             | `""`      |
| `temporal.tls.caCert.configMapName`  | ConfigMap holding the CA bundle, instead of a Secret                                                                                               | `""`      |
| `temporal.tls.caCert.key`            | Key of the CA bundle in the Secret or ConfigMap                                                                                                    | `ca.crt`  |
| `temporal.tls.clientCert.secretName` | Secret holding a client certificate and key for mTLS, mounted at `/etc/llamacloud/tls/temporal-client/`. A `kubernetes.io/tls` Secret works as is. | `""`      |
| `temporal.tls.clientCert.certKey`    | Key of the PEM client certificate in the Secret                                                                                                    | `tls.crt` |
| `temporal.tls.clientCert.keyKey`     | Key of the PEM private key in the Secret                                                                                                           | `tls.key` |

### Temporal Subchart Configuration

| Name                                                                                    | Description                                                                                                                                                                                                 | Value                        |
| --------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------- |
| `temporal-subchart.serviceAccount.create`                                               | Create a service account for Temporal                                                                                                                                                                       | `true`                       |
| `temporal-subchart.serviceAccount.name`                                                 | Name of the service account for Temporal                                                                                                                                                                    | `temporal-server`            |
| `temporal-subchart.web.enabled`                                                         | Enable Temporal Web UI                                                                                                                                                                                      | `true`                       |
| `temporal-subchart.web.service.port`                                                    | Port for Temporal Web UI service                                                                                                                                                                            | `80`                         |
| `temporal-subchart.web.resources`                                                       | Resource requests/limits for the Temporal Web UI                                                                                                                                                            | `{}`                         |
| `temporal-subchart.admintools.resources`                                                | Resource requests/limits for the Temporal admin-tools pod                                                                                                                                                   | `{}`                         |
| `temporal-subchart.server.config.persistence.defaultStore`                              | Name of the datastore used as default                                                                                                                                                                       | `default`                    |
| `temporal-subchart.server.config.persistence.visibilityStore`                           | Name of the datastore used for visibility                                                                                                                                                                   | `visibility`                 |
| `temporal-subchart.server.config.persistence.datastores.default.sql.pluginName`         | SQL plugin name (postgres12, postgres12_pgx, mysql8)                                                                                                                                                        | `postgres12`                 |
| `temporal-subchart.server.config.persistence.datastores.default.sql.driverName`         | SQL driver name (matches pluginName)                                                                                                                                                                        | `postgres12`                 |
| `temporal-subchart.server.config.persistence.datastores.default.sql.connectAddr`        | PostgreSQL host:port (override at deploy time; required for the schema-management job)                                                                                                                      | `""`                         |
| `temporal-subchart.server.config.persistence.datastores.default.sql.connectProtocol`    | Network protocol used to reach the SQL server (tcp for postgres-over-network)                                                                                                                               | `tcp`                        |
| `temporal-subchart.server.config.persistence.datastores.default.sql.databaseName`       | Database name for temporal default store                                                                                                                                                                    | `temporal`                   |
| `temporal-subchart.server.config.persistence.datastores.default.sql.user`               | PostgreSQL user (use same as postgresql.username)                                                                                                                                                           | `""`                         |
| `temporal-subchart.server.config.persistence.datastores.default.sql.existingSecret`     | Existing secret containing the password (Helm-only, stripped before rendering)                                                                                                                              | `temporal-postgresql-secret` |
| `temporal-subchart.server.config.persistence.datastores.default.sql.secretKey`          | Key inside existingSecret holding the password (defaults to "password")                                                                                                                                     | `password`                   |
| `temporal-subchart.server.config.persistence.datastores.default.sql.createDatabase`     | Have the chart's schema job create the database if missing (Helm-only)                                                                                                                                      | `true`                       |
| `temporal-subchart.server.config.persistence.datastores.default.sql.manageSchema`       | Have the chart's schema job set up and update the schema (Helm-only)                                                                                                                                        | `true`                       |
| `temporal-subchart.server.config.persistence.datastores.default.sql.maxConns`           | Maximum number of connections for default store                                                                                                                                                             | `20`                         |
| `temporal-subchart.server.config.persistence.datastores.default.sql.maxIdleConns`       | Maximum number of idle connections for default store                                                                                                                                                        | `20`                         |
| `temporal-subchart.server.config.persistence.datastores.default.sql.maxConnLifetime`    | Maximum connection lifetime for default store                                                                                                                                                               | `1h`                         |
| `temporal-subchart.server.config.persistence.datastores.visibility.sql.pluginName`      | SQL plugin name for visibility store                                                                                                                                                                        | `postgres12`                 |
| `temporal-subchart.server.config.persistence.datastores.visibility.sql.driverName`      | SQL driver name for visibility store                                                                                                                                                                        | `postgres12`                 |
| `temporal-subchart.server.config.persistence.datastores.visibility.sql.connectAddr`     | PostgreSQL host:port (override at deploy time)                                                                                                                                                              | `""`                         |
| `temporal-subchart.server.config.persistence.datastores.visibility.sql.connectProtocol` | Network protocol used to reach the SQL server (tcp for postgres-over-network)                                                                                                                               | `tcp`                        |
| `temporal-subchart.server.config.persistence.datastores.visibility.sql.databaseName`    | Database name for temporal visibility store                                                                                                                                                                 | `temporal_visibility`        |
| `temporal-subchart.server.config.persistence.datastores.visibility.sql.user`            | PostgreSQL user                                                                                                                                                                                             | `""`                         |
| `temporal-subchart.server.config.persistence.datastores.visibility.sql.existingSecret`  | Existing secret containing the password                                                                                                                                                                     | `temporal-postgresql-secret` |
| `temporal-subchart.server.config.persistence.datastores.visibility.sql.secretKey`       | Key inside existingSecret holding the password                                                                                                                                                              | `password`                   |
| `temporal-subchart.server.config.persistence.datastores.visibility.sql.createDatabase`  | Have the chart's schema job create the database if missing                                                                                                                                                  | `true`                       |
| `temporal-subchart.server.config.persistence.datastores.visibility.sql.manageSchema`    | Have the chart's schema job set up and update the schema                                                                                                                                                    | `true`                       |
| `temporal-subchart.server.config.persistence.datastores.visibility.sql.maxConns`        | Maximum number of connections for visibility store                                                                                                                                                          | `20`                         |
| `temporal-subchart.server.config.persistence.datastores.visibility.sql.maxIdleConns`    | Maximum number of idle connections for visibility store                                                                                                                                                     | `20`                         |
| `temporal-subchart.server.config.persistence.datastores.visibility.sql.maxConnLifetime` | Maximum connection lifetime for visibility store                                                                                                                                                            | `1h`                         |
| `temporal-subchart.server.dynamicConfig`                                                | Temporal dynamic config overrides. Enables Standalone Activities (requires Temporal Server >= 1.28; the three flags must be set together) and raises the per-host, per-namespace long-poll ceiling to 2400. | `{}`                         |
| `temporal-subchart.server.frontend.readinessProbe`                                      | Readiness probe for the Temporal frontend                                                                                                                                                                   | `{}`                         |
| `temporal-subchart.server.frontend.resources`                                           | Resource requests/limits for the Temporal frontend role                                                                                                                                                     | `{}`                         |
| `temporal-subchart.server.history.resources`                                            | Resource requests/limits for the Temporal history role                                                                                                                                                      | `{}`                         |
| `temporal-subchart.server.matching.resources`                                           | Resource requests/limits for the Temporal matching role                                                                                                                                                     | `{}`                         |
| `temporal-subchart.server.worker.resources`                                             | Resource requests/limits for the Temporal server worker role                                                                                                                                                | `{}`                         |

### Llama Agents Configuration

| Name                                    | Description                                                                                                                                                                                                                                                                                                                                                                                                                                             | Value   |
| --------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------- |
| `llamaAgents.enabled`                   | Feature gate. Auto-enabled when deploy=true or controlPlaneUrl is set. Set explicitly to override.                                                                                                                                                                                                                                                                                                                                                      | `nil`   |
| `llamaAgents.deploy`                    | Deploy the llama-agents subchart. CRDs must be pre-installed separately.                                                                                                                                                                                                                                                                                                                                                                                | `false` |
| `llamaAgents.controlPlaneUrl`           | External control plane URL (used when deploy=false).                                                                                                                                                                                                                                                                                                                                                                                                    | `""`    |
| `llamaAgents.allowBackendEgress`        | Render a NetworkPolicy permitting egress from agent deployment pods to the llamacloud backend pods on port 8000. Set to false to author your own.                                                                                                                                                                                                                                                                                                       | `true`  |
| `llamaAgents.useBackendPublicUrl`       | Point deployed agents at the public ingress instead of the in-cluster backend. Set true only when cluster network policy blocks agent→backend ClusterIP traffic.                                                                                                                                                                                                                                                                                        | `false` |
| `llamaAgents.crdVersion`                | Pinned `llama-agents-crds` chart version this release is validated against. Advisory only; the parent chart does not install CRDs. External BYOC consumers should `helm upgrade --install llama-agents-crds --version <crdVersion> oci://registry-1.docker.io/llamaindex/llama-agents-crds` cluster-wide before installing the parent chart. Kept in sync with the k8sctl component pin by infra/kubernetes/scripts/bump-cloud-llama-deploy-version.py. | `0.7.2` |
| `llamaAgents.createAppsNamespace`       | Create the `llama-agents-subchart.apps.namespace` Namespace from this chart. Set false when the namespace is pre-provisioned out-of-band (e.g. managed by cluster ops with PSA/istio/quota labels). When true, the Namespace is rendered with `helm.sh/resource-policy: keep` so `helm uninstall` leaves it and any pre-existing workloads alone.                                                                                                       | `true`  |
| `llamaAgents.controlPlaneBackupEnabled` | Take a periodic backup of the agents control plane, pruning backups older than 30 days. Defaults to `llamaAgents.deploy`: on when this release renders its own control plane, off when pointing at an external `controlPlaneUrl`. The backup API is not tenant-scoped and acts on the whole control plane, so only enable it for a control plane this release owns, never one shared with another environment.                                          | `nil`   |

### Llama Agents Subchart Configuration

| Name                                   | Description                                                                                                                                | Value          |
| -------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------ | -------------- |
| `llama-agents-subchart.apps.namespace` | Target namespace for operator-managed LlamaDeployment CRs + their child resources. Operator + control plane stay in the release namespace. | `llama-agents` |

### Bifrost (LLM gateway) Configuration

| Name             | Description                                       | Value   |
| ---------------- | ------------------------------------------------- | ------- |
| `bifrost.deploy` | Deploy the bifrost subchart. Disabled by default. | `false` |

### Bifrost Subchart Configuration

| Name                                                                         | Description                                                                                                                                                                                                                                                                                                                                                                           | Value          |
| ---------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------- |
| `bifrost-subchart.image.tag`                                                 | Bifrost container image tag. Pinned independently of the upstream chart appVersion. Override to use a different Bifrost release.                                                                                                                                                                                                                                                      | `v2.8.0`       |
| `bifrost-subchart.bifrost.client.enforceAuthOnInference`                     | Require a Bifrost virtual key (sk-bf-*) on inference requests. Defaults to false so the basic LlamaCloud integration works without keys: set provider keys under bifrost-subchart.bifrost.providers, then point LlamaCloud at Bifrost via config.llms.providerConfigs with any non-empty placeholder api_key. Set true to issue per-tenant virtual keys passed in the x-bf-vk header. | `false`        |
| `bifrost-subchart.bifrost.client.whitelistedRoutes`                          | Paths that skip Bifrost's dashboard auth and its setup lock: an exact path, or a prefix ending in `*`. Until dashboard auth is enabled, Bifrost refuses `/api`, `/ws` and `/metrics` to callers without its setup token; the default keeps `/metrics` open for the Bifrost ServiceMonitor. Virtual-key auth on inference still applies to whitelisted paths.                          | `["/metrics"]` |
| `bifrost-subchart.bifrost.client.compat.forceReasoningOnlyModelsToResponses` | Send chat calls for reasoning-only models to the Responses API. Bifrost defaults this to true, which drops the seed and logprobs that LlamaCloud reads; false keeps every chat call on Chat Completions.                                                                                                                                                                              | `false`        |

### Monitoring (Prometheus + Grafana) Configuration

| Name                                       | Description                                                                                                                                                                                                                                                                                      | Value                   |
| ------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ----------------------- |
| `monitoring.deploy`                        | Deploy the kube-prometheus-stack subchart (Prometheus Operator, Prometheus, Grafana, AlertManager). Disabled by default. If a Prometheus Operator is already present in the cluster, leave this false and use serviceMonitors.enabled below to register LlamaCloud's ServiceMonitors against it. | `false`                 |
| `monitoring.serviceMonitors.enabled`       | Render ServiceMonitor objects for LlamaCloud services. Requires the Prometheus Operator CRDs (monitoring.coreos.com/v1), from monitoring.deploy=true or an externally-managed operator. Templates render nothing if the CRDs are missing.                                                        | `false`                 |
| `monitoring.serviceMonitors.release`       | Value of the `release` label set on ServiceMonitor objects. Must match the Prometheus instance's serviceMonitorSelector (kube-prometheus-stack defaults to "kube-prometheus-stack").                                                                                                             | `kube-prometheus-stack` |
| `monitoring.serviceMonitors.interval`      | Scrape interval for ServiceMonitor endpoints.                                                                                                                                                                                                                                                    | `30s`                   |
| `monitoring.serviceMonitors.scrapeTimeout` | Scrape timeout for ServiceMonitor endpoints.                                                                                                                                                                                                                                                     | `10s`                   |

### kube-prometheus-stack Subchart Configuration

| Name                                          | Description                                                                                                                                                                            | Value   |
| --------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------- |
| `kube-prometheus-stack-subchart.crds.enabled` | Have the subchart install Prometheus Operator CRDs. Defaults to false to avoid conflicts in clusters that already have a Prometheus Operator. Set true on a fresh cluster without one. | `false` |

### Ingress Configuration

| Name                       | Description                               | Value   |
| -------------------------- | ----------------------------------------- | ------- |
| `ingress.enabled`          | Whether to enable the ingress             | `false` |
| `ingress.annotations`      | Annotations to add to the ingress         | `{}`    |
| `ingress.host`             | Hostname to use for the ingress           | `""`    |
| `ingress.tlsSecretName`    | TLS secret name to use for the ingress    | `""`    |
| `ingress.ingressClassName` | Ingress class name to use for the ingress | `""`    |

### Application Configuration

| Name                | Description                                                                                                                                                                                                                                        | Value  |
| ------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------ |
| `config.logLevel`   | Log level for the application (DEBUG, INFO, WARNING, ERROR, CRITICAL)                                                                                                                                                                              | `INFO` |
| `config.v1.enabled` | Whether legacy Parse v1 and Pipelines APIs are activated. When false, V1_ENABLED=false is injected and these requests return 410. Defaults true; set false after migrating to Parse v2 and Index. Requires an app version with V1_ENABLED support. | `true` |

### LLMs Configuration

| Name                                | Description                                                               | Value   |
| ----------------------------------- | ------------------------------------------------------------------------- | ------- |
| `config.llms.customerPaysProviders` | Set true when the model providers configured here bill your own accounts. | `false` |

### OpenAI Configuration

| Name                         | Description                                               | Value |
| ---------------------------- | --------------------------------------------------------- | ----- |
| `config.llms.openAi.apiKey`  | OpenAI API key                                            | `""`  |
| `config.llms.openAi.secret`  | Name of the existing secret to use for the OpenAI API key | `""`  |
| `config.llms.openAi.baseUrl` | OpenAI base URL                                           | `""`  |

### Anthropic Configuration

| Name                            | Description                                                  | Value |
| ------------------------------- | ------------------------------------------------------------ | ----- |
| `config.llms.anthropic.apiKey`  | Anthropic API key                                            | `""`  |
| `config.llms.anthropic.secret`  | Name of the existing secret to use for the Anthropic API key | `""`  |
| `config.llms.anthropic.baseUrl` | Anthropic base URL override                                  | `""`  |

### Google Gemini Configuration

| Name                         | Description                                                      | Value |
| ---------------------------- | ---------------------------------------------------------------- | ----- |
| `config.llms.gemini.apiKey`  | Google Gemini API key                                            | `""`  |
| `config.llms.gemini.secret`  | Name of the existing secret to use for the Google Gemini API key | `""`  |
| `config.llms.gemini.baseUrl` | Google Gemini base URL override                                  | `""`  |

### Azure OpenAI Configuration

| Name                                  | Description                                                     | Value |
| ------------------------------------- | --------------------------------------------------------------- | ----- |
| `config.llms.azureOpenAi.secret`      | Name of the existing secret to use for the Azure OpenAI API key | `""`  |
| `config.llms.azureOpenAi.deployments` | Azure OpenAI deployments                                        | `[]`  |

### AWS Bedrock Configuration

| Name                                               | Description                                                                               | Value                                       |
| -------------------------------------------------- | ----------------------------------------------------------------------------------------- | ------------------------------------------- |
| `config.llms.awsBedrock.region`                    | AWS Bedrock region                                                                        | `""`                                        |
| `config.llms.awsBedrock.accessKeyId`               | AWS Bedrock access key ID                                                                 | `""`                                        |
| `config.llms.awsBedrock.secretAccessKey`           | AWS Bedrock secret access key                                                             | `""`                                        |
| `config.llms.awsBedrock.sonnet3_5ModelVersionName` | Sonnet 3.5 model version name example. Usually needs a 'us.', 'global.', or 'eu.' prefix. | `anthropic.claude-3-5-sonnet-20240620-v1:0` |
| `config.llms.awsBedrock.sonnet4_5ModelVersionName` | Sonnet 4.5 model version name example. Usually needs a 'us.', 'global.', or 'eu.' prefix. | `anthropic.claude-sonnet-4-5-20250929-v1:0` |
| `config.llms.awsBedrock.haiku4_5ModelVersionName`  | Haiku 4.5 model version name example. Usually needs a 'us.', 'global.', or 'eu.' prefix.  | `anthropic.claude-haiku-4-5-20251001-v1:0`  |
| `config.llms.awsBedrock.secret`                    | Name of the existing secret to use for the AWS Bedrock API key                            | `""`                                        |

### Google Vertex AI Configuration

| Name                                         | Description                                                         | Value |
| -------------------------------------------- | ------------------------------------------------------------------- | ----- |
| `config.llms.googleVertexAi.projectId`       | Google Vertex AI project id                                         | `""`  |
| `config.llms.googleVertexAi.location`        | Google Vertex AI location                                           | `""`  |
| `config.llms.googleVertexAi.credentialsJson` | Google Vertex AI credentials JSON                                   | `""`  |
| `config.llms.googleVertexAi.secret`          | Name of the existing secret to use for the Google Vertex AI API key | `""`  |
| `config.llms.googleVertexAi.baseUrl`         | Google Vertex AI base URL override                                  | `""`  |

### Custom LLM Provider Configurations

| Name                          | Description                                                                                                                                                          | Value |
| ----------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----- |
| `config.llms.providerConfigs` | Custom LLM provider configurations as structured data (array of provider config entries)                                                                             | `[]`  |
| `config.llms.modelPolicy`     | Model choice per product, tier and version, keyed by `product/tier/version` selectors. When set, the secret holds `{"providerConfigs": [...], "modelPolicy": {...}}` | `{}`  |

### Default Index Configuration

| Name                                              | Description                                                                                                                                                                                                                                                             | Value |
| ------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----- |
| `config.defaultIndex.secret`                      | Name of an existing secret providing the DEFAULT_INDEX_* environment variables (overrides the inline values below)                                                                                                                                                      | `""`  |
| `config.defaultIndex.mongo.uri`                   | MongoDB connection URI for the platform-managed document store (uri, db, and collection must be set together)                                                                                                                                                           | `""`  |
| `config.defaultIndex.mongo.db`                    | MongoDB database name for the platform-managed document store                                                                                                                                                                                                           | `""`  |
| `config.defaultIndex.mongo.collection`            | MongoDB collection name for the platform-managed document store                                                                                                                                                                                                         | `""`  |
| `config.defaultIndex.turbopuffer.apiKey`          | Turbopuffer API key for platform-managed vector namespaces                                                                                                                                                                                                              | `""`  |
| `config.defaultIndex.turbopuffer.region`          | Turbopuffer region for namespaces created by the platform (optional)                                                                                                                                                                                                    | `""`  |
| `config.defaultIndex.turbopuffer.namespacePrefix` | Prefix prepended to platform-managed namespace names (optional)                                                                                                                                                                                                         | `""`  |
| `config.defaultIndex.postgres.host`               | PostgreSQL host for the platform-managed vector store (defaults to postgresql.host)                                                                                                                                                                                     | `""`  |
| `config.defaultIndex.postgres.port`               | PostgreSQL port for the platform-managed vector store (defaults to postgresql.port)                                                                                                                                                                                     | `""`  |
| `config.defaultIndex.postgres.database`           | PostgreSQL database for the platform-managed vector store (defaults to postgresql.database)                                                                                                                                                                             | `""`  |
| `config.defaultIndex.postgres.username`           | PostgreSQL user for the platform-managed vector store (defaults to postgresql.username)                                                                                                                                                                                 | `""`  |
| `config.defaultIndex.postgres.password`           | PostgreSQL password for the platform-managed vector store (defaults to postgresql.password)                                                                                                                                                                             | `""`  |
| `config.defaultIndex.destination`                 | Default destination for new directory indexes. Accepted values: "turbopuffer", "mongodb", "postgres". When unset the backend falls back to "mongodb" ("postgres" when MongoDB is disabled, on app versions with MONGO_DISABLED support).                                | `""`  |
| `config.defaultIndex.embeddingModel`              | Embedding model id for directory indexes, e.g. "amazon-titan-embed-text-v2" or "cohere-embed-v4" when only AWS Bedrock is configured. The LLM provider config must serve it. Empty uses "openai-text-embedding-3-small". Indexes built before a change need a new sync. | `""`  |

### Managed Embeddings Configuration

| Name                               | Description                                                                                                                                                                                                              | Value   |
| ---------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ------- |
| `config.managedEmbeddings.enabled` | Offer managed embeddings as a default option when creating indexes (also requires an embedding model such as openai-text-embedding-3-small registered in the LLM provider config). Applied to both backend and frontend. | `false` |

### Managed Inference Configuration

| Name                             | Description                                                                                                                     | Value |
| -------------------------------- | ------------------------------------------------------------------------------------------------------------------------------- | ----- |
| `config.managedInference.url`    | Private-link URL of the managed inference gateway. Empty keeps every inference call and usage on the install.                   | `""`  |
| `config.managedInference.apiKey` | Gateway API key. The chart stores it in a Secret.                                                                               | `""`  |
| `config.managedInference.secret` | Name of an existing Secret holding the gateway API key under the key MANAGED_INFERENCE_GATEWAY_API_KEY. Used instead of apiKey. | `""`  |

### Connectors Configuration

| Name                                     | Description                                                                                                                                                                                                                                                                                                                                                                                                                                               | Value                                                                                                            |
| ---------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------- |
| `config.connectors.enabledAuthTypes`     | Comma-separated `integration:auth_type` pairs this deployment offers. The backend refuses any other pair, and the "Add connection" dialog offers only the pairs listed here whose keys are set. Available pairs: google_drive:oauth, google_drive:service_account, sharepoint:oauth, sharepoint:service_account, s3:service_account, confluence:oauth, confluence:api_key, jira:oauth, jira:api_key, github:api_key. Set it empty to offer no connectors. | `google_drive:oauth,google_drive:service_account,sharepoint:oauth,sharepoint:service_account,s3:service_account` |
| `config.connectors.oauthReturnUrl`       | Page the OAuth provider redirects to after consent. OAuth grants are held in this deployment's own token vault. Must also be registered as a redirect URI on your OAuth app (Entra, Google). Defaults to `<scheme>://<ingress.host>/credential-brokers/return` when `ingress.host` is set.                                                                                                                                                                | `""`                                                                                                             |
| `config.connectors.credentialsKmsKeyArn` | AWS KMS key ARN or alias ARN that encrypts the credentials a connection stores (service-account keys, app-registration secrets). The backend and Temporal worker pods need kms:GenerateDataKey, kms:Decrypt and kms:DescribeKey on it. Alternative to CONNECTOR_MASTER_KEY in `config.connectors.secret`.                                                                                                                                                 | `""`                                                                                                             |
| `config.connectors.tokenVaultKmsKeyArn`  | AWS KMS key ARN or alias ARN that encrypts OAuth grants held by the in-house broker. Same permissions as above. Alternative to TOKEN_VAULT_MASTER_KEY in `config.connectors.secret`.                                                                                                                                                                                                                                                                      | `""`                                                                                                             |
| `config.connectors.secret`               | Name of an existing secret holding connector keys, each a random key generated with `openssl rand -base64 32`. CONNECTOR_AUTH_SEAL_KEY is required for OAuth connections. CONNECTOR_MASTER_KEY and TOKEN_VAULT_MASTER_KEY are needed only when the matching KMS key above is not set, and must be two different keys.                                                                                                                                     | `""`                                                                                                             |

### authentication Configuration


### Basic Auth configuration

| Name                                               | Description                                           | Value   |
| -------------------------------------------------- | ----------------------------------------------------- | ------- |
| `config.authentication.basicAuth.enabled`          | Enable Basic Auth for the backend                     | `false` |
| `config.authentication.basicAuth.validEmailDomain` | Valid email domain for the application                | `""`    |
| `config.authentication.basicAuth.jwtSecret`        | JWT secret for the backend                            | `""`    |
| `config.authentication.basicAuth.secret`           | Name of the existing secret to use for the JWT secret | `""`    |

### OpenID Connect configuration

| Name                                      | Description                                               | Value   |
| ----------------------------------------- | --------------------------------------------------------- | ------- |
| `config.authentication.oidc.enabled`      | Enable OIDC for the backend                               | `false` |
| `config.authentication.oidc.discoveryUrl` | OIDC discovery URL                                        | `""`    |
| `config.authentication.oidc.clientId`     | OIDC client ID                                            | `""`    |
| `config.authentication.oidc.clientSecret` | OIDC client secret                                        | `""`    |
| `config.authentication.oidc.secret`       | Name of the existing secret to use for OIDC configuration | `""`    |

### Customer-configured WorkOS configuration

| Name                                                        | Description                                                                       | Value   |
| ----------------------------------------------------------- | --------------------------------------------------------------------------------- | ------- |
| `config.authentication.customerConfigured.enabled`          | Enable customer-configured WorkOS authentication for the backend                  | `false` |
| `config.authentication.customerConfigured.oidcDiscoveryUrl` | WorkOS/AuthKit OIDC discovery URL                                                 | `""`    |
| `config.authentication.customerConfigured.cliClientId`      | WorkOS CLI client ID                                                              | `""`    |
| `config.authentication.customerConfigured.webClientId`      | WorkOS web client ID                                                              | `""`    |
| `config.authentication.customerConfigured.cookiePassword`   | Password for sealing WorkOS session cookies                                       | `""`    |
| `config.authentication.customerConfigured.apiKey`           | WorkOS API key                                                                    | `""`    |
| `config.authentication.customerConfigured.redirectUri`      | WorkOS OAuth callback URI                                                         | `""`    |
| `config.authentication.customerConfigured.frontendUrl`      | Browser-facing frontend URL for auth redirects                                    | `""`    |
| `config.authentication.customerConfigured.baseUrl`          | Optional WorkOS API base URL override                                             | `""`    |
| `config.authentication.customerConfigured.e2eLoginToken`    | Test installs only. Enables the e2e password login route behind this shared token | `""`    |
| `config.authentication.customerConfigured.secret`           | Name of the existing secret to use for customer-configured WorkOS configuration   | `""`    |

### Storage Buckets Configuration

| Name                                             | Description                                                        | Value                                |
| ------------------------------------------------ | ------------------------------------------------------------------ | ------------------------------------ |
| `config.storageBuckets.provider`                 | Cloud storage provider                                             | `aws`                                |
| `config.storageBuckets.extraEnvVariables`        | Extra environment variables to add to the pods for storage buckets | `{}`                                 |
| `config.storageBuckets.signatureVersion`         | AWS S3 signature version override                                  | `""`                                 |
| `config.storageBuckets.parsedDocuments`          | Cloud storage bucket name                                          | `llama-platform-parsed-documents`    |
| `config.storageBuckets.parsedEtl`                | Cloud storage bucket name                                          | `llama-platform-etl`                 |
| `config.storageBuckets.parsedExternalComponents` | Cloud storage bucket name                                          | `llama-platform-external-components` |
| `config.storageBuckets.parsedFileParsing`        | Cloud storage bucket name                                          | `llama-platform-file-parsing`        |
| `config.storageBuckets.parsedRawFile`            | Cloud storage bucket name                                          | `llama-platform-raw-files`           |
| `config.storageBuckets.parseOutput`              | Cloud storage bucket name                                          | `llama-cloud-parse-output`           |
| `config.storageBuckets.parsedFileScreenshot`     | Cloud storage bucket name                                          | `llama-platform-file-screenshots`    |
| `config.storageBuckets.extractOutput`            | Cloud storage bucket name                                          | `llama-platform-extract-output`      |
| `config.storageBuckets.parseFileUpload`          | Cloud storage bucket name                                          | `llama-platform-file-parsing`        |
| `config.storageBuckets.parseFileOutput`          | Cloud storage bucket name                                          | `llama-platform-file-parsing`        |

### S3Proxy Configuration

| Name                                                           | Description                                                                                                            | Value                                                                                                        |
| -------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------ |
| `config.storageBuckets.s3proxy.enabled`                        | Run the S3Proxy sidecar                                                                                                | `false`                                                                                                      |
| `config.storageBuckets.s3proxy.nativeSidecar`                  | Run S3Proxy as a native sidecar and wait for its TCP port before starting app containers. Requires Kubernetes >= 1.29. | `false`                                                                                                      |
| `config.storageBuckets.s3proxy.image`                          | S3Proxy image                                                                                                          | `docker.io/andrewgaul/s3proxy:4.1.1@sha256:87662b2a5afcdfa5f478a1c61650bae4c87bbd15f6ff2823236bcfd66ef7fe04` |
| `config.storageBuckets.s3proxy.imagePullPolicy`                | S3Proxy image pull policy                                                                                              | `IfNotPresent`                                                                                               |
| `config.storageBuckets.s3proxy.containerPort`                  | Port S3Proxy listens on, on 127.0.0.1 only. App containers in the pod reach it on localhost.                           | `8080`                                                                                                       |
| `config.storageBuckets.s3proxy.logLevel`                       | S3Proxy log level. Falls back to config.logLevel, then "info", when empty.                                             | `""`                                                                                                         |
| `config.storageBuckets.s3proxy.securityContext`                | Security context for the S3Proxy container                                                                             | `{}`                                                                                                         |
| `config.storageBuckets.s3proxy.resources`                      | Set container requests and limits for different resources like CPU or memory                                           | `{}`                                                                                                         |
| `config.storageBuckets.s3proxy.azureWorkloadIdentity.enabled`  | Label S3Proxy pods for the AKS workload identity webhook and authenticate with a federated token                       | `false`                                                                                                      |
| `config.storageBuckets.s3proxy.azureWorkloadIdentity.clientId` | Client ID of the user-assigned managed identity S3Proxy authenticates as                                               | `""`                                                                                                         |
| `config.storageBuckets.s3proxy.config`                         | S3Proxy configuration ENV variables                                                                                    | `{}`                                                                                                         |

### Frontend Configuration

| Name                                    | Description                                                                                                                                                                                                                                                                                                                                                                          | Value  |
| --------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ------ |
| `config.frontend.enabled`               | Enable Frontend service                                                                                                                                                                                                                                                                                                                                                              | `true` |
| `config.frontend.storageBrowserOrigins` | Comma-separated origins the browser fetches presigned document bytes from, for the CSP connect-src allow-list. Leave empty where presigned URLs are routed through /api/s3-proxy.                                                                                                                                                                                                    | `""`   |
| `config.frontend.enforceConnectSrc`     | Enforce the CSP connect-src allow-list, which limits the hosts the browser may send data to. Leave null to enforce only when the browser's storage path is covered: `config.storageBuckets.s3proxy.enabled` with `ingress.host` set, or `storageBrowserOrigins` listing the object-store origins. Otherwise document previews fetched straight from object storage would be blocked. | `nil`  |

### MCP Configuration

| Name                                 | Description                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          | Value   |
| ------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ------- |
| `config.mcp.enabled`                 | Enable the MCP server, which serves agent clients against this deployment                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            | `false` |
| `config.mcp.region`                  | Region this deployment serves, reported to MCP clients                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               | `na`    |
| `config.mcp.llamaCloudBaseUrl`       | LlamaCloud API the MCP server calls. Defaults to the in-cluster backend Service. A public host must use https.                                                                                                                                                                                                                                                                                                                                                                                                                                                                       | `nil`   |
| `config.mcp.allowPrivateUploadHosts` | Allow uploadFileByUrl to fetch from private addresses, for documents hosted inside the cluster                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       | `false` |
| `config.mcp.publicUrl`               | Browser-reachable URL of this deployment's MCP server, without a path. The web UI offers MCP client configuration only when this is set, since that config must name a host the user's agent can reach. Give MCP its own hostname, e.g. https://mcp.your-llamacloud-host. When it differs from ingress.host the chart adds an Ingress rule routing it to the llamacloud-mcp Service, and ingress.tlsSecretName must cover both names. Use a URL on ingress.host only if you route MCP yourself; the chart adds no rule there because MCP answers on paths the frontend already owns. | `""`    |

### API Rate Limits Configuration

| Name                                        | Description                                     | Value |
| ------------------------------------------- | ----------------------------------------------- | ----- |
| `config.rateLimits.parseApiCreationQueries` | Parse job creation: requests allowed per window | `500` |
| `config.rateLimits.parseApiCreationSeconds` | Parse job creation: window length (seconds)     | `10`  |
| `config.rateLimits.parseApiQueryQps`        | Parse API query ops (queries per second)        | `80`  |
| `config.rateLimits.parseApiListQps`         | Parse API list ops (queries per second)         | `5`   |
| `config.rateLimits.extractApiCreationQps`   | Extract job creation (queries per second)       | `40`  |
| `config.rateLimits.extractApiQueryQps`      | Extract API query ops (queries per second)      | `80`  |
| `config.rateLimits.extractApiListQps`       | Extract API list ops (queries per second)       | `5`   |
| `config.rateLimits.extractAgentCreationQps` | Extract agent creation (queries per second)     | `10`  |
| `config.rateLimits.classifyApiCreationQps`  | Classify job creation (queries per second)      | `40`  |
| `config.rateLimits.classifyApiQueryQps`     | Classify API query ops (queries per second)     | `80`  |
| `config.rateLimits.classifyApiListQps`      | Classify API list ops (queries per second)      | `5`   |
| `config.rateLimits.splitApiCreationQps`     | Split job creation (queries per second)         | `40`  |
| `config.rateLimits.splitApiQueryQps`        | Split API query ops (queries per second)        | `80`  |
| `config.rateLimits.spreadsheetCreationQpm`  | Spreadsheet job creation (queries per minute)   | `60`  |
| `config.rateLimits.spreadsheetApiQueryQps`  | Spreadsheet API query ops (queries per second)  | `80`  |
| `config.rateLimits.spreadsheetApiListQps`   | Spreadsheet API list ops (queries per second)   | `5`   |
| `config.rateLimits.usageApiQueryQps`        | Usage API query ops (queries per second)        | `20`  |

### Usage Caps Configuration

| Name                                      | Description                                                                                                                                                                                                                                                           | Value |
| ----------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----- |
| `config.usageCaps.enforcementMode`        | Cap behavior: `off` skips evaluation, `observe` logs the would-block and allows, `enforce` rejects the request with HTTP 402                                                                                                                                          | `off` |
| `config.usageCaps.defaultDailyCredits`    | Global default for the per-organization daily credit cap. Null leaves organizations uncapped daily                                                                                                                                                                    | `nil` |
| `config.usageCaps.readFromRollup`         | Read spend from the daily rollup, which refreshes at most every 10 minutes. False reads usagemetric directly: slower per check, but the number is current to within seconds                                                                                           | `nil` |
| `config.usageCaps.executionGateSkipCache` | Read spend uncached in a gate that runs after a job holds its concurrency slot. The cached read lags one read behind for a job that outlives its TTL, so with this off a breached project can run one extra job past the cap. Costs one aggregate per job             | `nil` |
| `config.usageCaps.defaultMonthlyCredits`  | Global default for the per-organization monthly credit cap. Null leaves organizations uncapped monthly                                                                                                                                                                | `nil` |
| `config.usageCaps.creditRateOverrides`    | Credits per unit used by local usage caps, keyed by billable product name. Existing usage keeps its recorded quota amount. Commercial reporting still uses catalog or contract rates. Deployments billing directly through Metronome use commercial credits for caps. | `{}`  |

### LlamaExtract Configuration

| Name                                      | Description                                                | Value                 |
| ----------------------------------------- | ---------------------------------------------------------- | --------------------- |
| `config.extraction.schemaGenerationModel` | LlamaExtract schema generation model (openai-gpt-4-1-mini) | `openai-gpt-4-1-mini` |
| `config.extraction.maxPages`              | LlamaExtract max pages allowed                             | `500`                 |
| `config.extraction.maxFileSizeMb`         | LlamaExtract max file size (MB) allowed                    | `100`                 |

### Jobs Configuration

| Name                                                 | Description                                                                                                                                                 | Value      |
| ---------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------- |
| `config.jobs.enableLimits`                           | Enforce the job limits below. Off means a project runs as many jobs at once as it can submit. Never limits Split, LlamaSheets, or Index v2 data source sync | `false`    |
| `config.jobs.maxConcurrentJobsPerProject`            | Concurrent jobs per project, counted separately per Document processing product (Parse, Extract, etc.)                                                      | `100`      |
| `config.jobs.maxJobsInExecutionPerJobType`           | Concurrent Index v1 sync jobs, per type per project. Includes the file update job that creates one Parse job per file                                       | `10`       |
| `config.jobs.maxDocumentIngestionJobsInExecution`    | Concurrent Index v1 document ingestion jobs per project                                                                                                     | `1`        |
| `config.jobs.maxIndexJobsInExecution`                | Concurrent Index v1 jobs per index, across types                                                                                                            | `100000`   |
| `config.jobs.includeJobErrorDetails`                 | Whether to always include job error details in API and the UI                                                                                               | `true`     |
| `config.jobs.defaultTransformDocumentTimeoutSeconds` | Default timeout in seconds for document transformation jobs                                                                                                 | `240`      |
| `config.jobs.transformEmbeddingCharLimit`            | Character limit for transform embedding operations                                                                                                          | `11520000` |

### LlamaParse Configuration

| Name                                                                  | Description                                                                                                                                                                                                                                                                                                                                                                                                                          | Value   |
| --------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ------- |
| `config.parse.debugMode`                                              | Enable debug mode for LlamaParse                                                                                                                                                                                                                                                                                                                                                                                                     | `false` |
| `config.parse.maxQueueConcurrency`                                    | Max number of jobs the worker can process at the same time                                                                                                                                                                                                                                                                                                                                                                           | `3`     |
| `config.parse.preferedPremiumModel`                                   | Prefered premium LLM model to use for the application                                                                                                                                                                                                                                                                                                                                                                                | `""`    |
| `config.parse.quarantineWorkerEnabled`                                | Deploy a dedicated LlamaParse quarantine worker (isolated poison-document lane). Off by default; nothing dispatches to its task queue unless the quarantine re-dispatch is also enabled.                                                                                                                                                                                                                                             | `false` |
| `config.parse.ocrLanguageDetectionEnabled`                            | Detect each page's script and run the matching OCR language model for Fast, Cost Effective and Agentic jobs with OCR on that set no language. Off by default.                                                                                                                                                                                                                                                                        | `false` |
| `config.parse.multiActivityWorkflowEnabled`                           | Run Parse jobs with per-project page concurrency limits configured under `config.parse.pageSemaphore`. Off by default.                                                                                                                                                                                                                                                                                                               | `false` |
| `config.parse.pageSemaphore`                                          | Per-project and optional shared page concurrency limits for `cost_effective`, `agentic`, and `agentic_plus` (applies when `config.parse.multiActivityWorkflowEnabled` is `true`). Supports `floor`, `limit`, `scale_up_pages_per_min`, `target_utilization`, `measurement_window_seconds`, `global_floor`, `global_limit`, `global_scale_up_ratio_per_min`, and `global_scale_up_pages_per_min`. Omitted keys use built-in defaults. | `{}`    |
| `config.parse.ocriaCapacityRetryBudgetMs`                             | Retry wait budget in milliseconds when OCRia endpoints are at capacity. Leave null for the default budget, or set `0` to disable capacity retries.                                                                                                                                                                                                                                                                                   | `nil`   |
| `config.parse.concurrency.accurateModeLLMConcurrency`                 | concurrency setting                                                                                                                                                                                                                                                                                                                                                                                                                  | `""`    |
| `config.parse.concurrency.multimodalModelConcurrency`                 | concurrency setting                                                                                                                                                                                                                                                                                                                                                                                                                  | `""`    |
| `config.parse.concurrency.premiumModeModelConcurrency`                | concurrency setting                                                                                                                                                                                                                                                                                                                                                                                                                  | `""`    |
| `config.parse.concurrency.ocrConcurrency`                             | ocr concurrency setting                                                                                                                                                                                                                                                                                                                                                                                                              | `""`    |
| `config.parse.concurrency.layoutExtractionConcurrency`                | layout extraction concurrency setting                                                                                                                                                                                                                                                                                                                                                                                                | `""`    |
| `config.parse.concurrency.layoutModeBlockParseConcurrency`            | layout mode block parse concurrency setting                                                                                                                                                                                                                                                                                                                                                                                          | `""`    |
| `config.parse.concurrency.layoutModePageConcurrency`                  | layout mode page concurrency setting                                                                                                                                                                                                                                                                                                                                                                                                 | `""`    |
| `config.parse.concurrency.layoutModeReadingOrderDetectionConcurrency` | layout mode reading order detection concurrency setting                                                                                                                                                                                                                                                                                                                                                                              | `""`    |
| `config.parse.concurrency.gemini25Flash`                              | gemini25Flash concurrency setting                                                                                                                                                                                                                                                                                                                                                                                                    | `""`    |
| `config.parse.concurrency.gemini25Pro`                                | gemini25Pro concurrency setting                                                                                                                                                                                                                                                                                                                                                                                                      | `""`    |
| `config.parse.concurrency.gemini20Flash`                              | gemini20Flash concurrency setting                                                                                                                                                                                                                                                                                                                                                                                                    | `""`    |
| `config.parse.concurrency.gemini20FlashLite`                          | gemini20FlashLite concurrency setting                                                                                                                                                                                                                                                                                                                                                                                                | `""`    |
| `config.parse.concurrency.gemini15Flash`                              | gemini15Flash concurrency setting                                                                                                                                                                                                                                                                                                                                                                                                    | `""`    |
| `config.parse.concurrency.gemini15Pro`                                | gemini15Pro concurrency setting                                                                                                                                                                                                                                                                                                                                                                                                      | `""`    |
| `config.parse.concurrency.openaiGpt4oMini`                            | openaiGpt4oMini concurrency setting                                                                                                                                                                                                                                                                                                                                                                                                  | `""`    |
| `config.parse.concurrency.openaiGpt4o`                                | openaiGpt4o concurrency setting                                                                                                                                                                                                                                                                                                                                                                                                      | `""`    |
| `config.parse.concurrency.openaiGpt41`                                | openaiGpt41 concurrency setting                                                                                                                                                                                                                                                                                                                                                                                                      | `""`    |
| `config.parse.concurrency.openaiGpt41Mini`                            | openaiGpt41Mini concurrency setting                                                                                                                                                                                                                                                                                                                                                                                                  | `""`    |
| `config.parse.concurrency.openaiGpt41Nano`                            | openaiGpt41Nano concurrency setting                                                                                                                                                                                                                                                                                                                                                                                                  | `""`    |
| `config.parse.concurrency.openaiGpt5`                                 | openaiGpt5 concurrency setting                                                                                                                                                                                                                                                                                                                                                                                                       | `""`    |
| `config.parse.concurrency.openaiGpt5Mini`                             | openaiGpt5Mini concurrency setting                                                                                                                                                                                                                                                                                                                                                                                                   | `""`    |
| `config.parse.concurrency.openaiGpt5Nano`                             | openaiGpt5Nano concurrency setting                                                                                                                                                                                                                                                                                                                                                                                                   | `""`    |
| `config.parse.concurrency.openaiWhisper1`                             | openaiWhisper1 concurrency setting                                                                                                                                                                                                                                                                                                                                                                                                   | `""`    |
| `config.parse.concurrency.anthropicSonnet37`                          | anthropicSonnet37 concurrency setting                                                                                                                                                                                                                                                                                                                                                                                                | `""`    |
| `config.parse.concurrency.anthropicSonnet35`                          | anthropicSonnet35 concurrency setting                                                                                                                                                                                                                                                                                                                                                                                                | `""`    |
| `config.parse.concurrency.anthropicSonnet40`                          | anthropicSonnet40 concurrency setting                                                                                                                                                                                                                                                                                                                                                                                                | `""`    |
| `config.parse.concurrency.anthropicSonnet45`                          | anthropicSonnet45 concurrency setting                                                                                                                                                                                                                                                                                                                                                                                                | `""`    |
| `config.parse.concurrency.anthropicHaiku35`                           | anthropicHaiku35 concurrency setting                                                                                                                                                                                                                                                                                                                                                                                                 | `""`    |
| `config.parse.concurrency.anthropicHaiku45`                           | anthropicHaiku45 concurrency setting                                                                                                                                                                                                                                                                                                                                                                                                 | `""`    |

### LlamaParse Models Configuration

| Name                          | Description                                                                                        | Value   |
| ----------------------------- | -------------------------------------------------------------------------------------------------- | ------- |
| `config.parseModels.allInOne` | Consolidate enabled parse model servers (OCR and Layout) into a single llamaParseModels Deployment | `false` |
| `config.parseModels.gpu`      | Enable GPU acceleration for the consolidated all-in-one model server (if false, uses CPU backend)  | `false` |

### LlamaParse-OCR Configuration

| Name                                  | Description                                                                | Value   |
| ------------------------------------- | -------------------------------------------------------------------------- | ------- |
| `config.parseOcr.enabled`             | Enable LlamaParseOcr                                                       | `true`  |
| `config.parseOcr.gpu`                 | Enable GPU acceleration for OCR processing (if false, uses CPU backend)    | `false` |
| `config.parseLayoutDetection.enabled` | Enable LlamaParse Layout Detection                                         | `true`  |
| `config.parseLayoutDetection.gpu`     | Enable GPU acceleration for Layout processing (if false, uses CPU backend) | `false` |

### Form Field Detection Configuration

| Name                                     | Description                                                                                                                         | Value   |
| ---------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------- | ------- |
| `config.parseFormFieldDetection.enabled` | Enable LlamaParse form field detection, in-cluster or through the managed inference gateway when config.managedInference.url is set | `false` |
| `config.parseFormFieldDetection.gpu`     | Enable GPU acceleration for form field detection (if false, uses CPU backend)                                                       | `false` |

### Temporal Configuration

| Name                                                     | Description                                                                                                                                                                                                                                                                                                          | Value                                                                                            |
| -------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------ |
| `config.temporal.workerRegistryProfile`                  | Temporal worker registry profile (default or consolidated)                                                                                                                                                                                                                                                           | `consolidated`                                                                                   |
| `config.temporal.namespace`                              | Temporal registered namespace                                                                                                                                                                                                                                                                                        | `""`                                                                                             |
| `config.temporal.schedulesStartPaused`                   | Create Temporal schedules paused (TEMPORAL_WORKER_REGISTRY_SCHEDULES_START_PAUSED). For a standby blue/green install that shares a database with the live one: its scheduled sweeps stay off until you unpause them with `temporal schedule toggle --unpause`. A schedule that already exists keeps its pause state. | `false`                                                                                          |
| `config.temporal.externalPayloadStorage.enabled`         | Store oversized Temporal payloads outside workflow history                                                                                                                                                                                                                                                           | `false`                                                                                          |
| `config.temporal.externalPayloadStorage.bucketName`      | S3 bucket for external Temporal payloads                                                                                                                                                                                                                                                                             | `""`                                                                                             |
| `config.temporal.externalPayloadStorage.thresholdBytes`  | Serialized payload size threshold. Empty uses the Temporal SDK default.                                                                                                                                                                                                                                              | `""`                                                                                             |
| `config.temporal.jobCleanup.image`                       | Image for the kubectl job cleanup hook                                                                                                                                                                                                                                                                               | `bitnami/kubectl:latest@sha256:2e3118eead7cc4090a4a682f39b6532e8788955b3560e24694255d5bf6760e07` |
| `config.temporal.searchAttributesJob.enabled`            | Enable the search attributes job                                                                                                                                                                                                                                                                                     | `true`                                                                                           |
| `config.temporal.searchAttributesJob.image`              | Image for temporal admin tools                                                                                                                                                                                                                                                                                       | `docker.io/temporalio/admin-tools:1.31.2`                                                        |
| `config.temporal.searchAttributesJob.attributes[0].name` | Name of the first search attribute                                                                                                                                                                                                                                                                                   | `Project`                                                                                        |
| `config.temporal.searchAttributesJob.attributes[0].type` | Type of the first search attribute (Text, Keyword, Int, Double, Bool, Datetime, KeywordList)                                                                                                                                                                                                                         | `Keyword`                                                                                        |
| `config.temporal.searchAttributesJob.attributes[1].name` | Name of the second search attribute                                                                                                                                                                                                                                                                                  | `Organization`                                                                                   |
| `config.temporal.searchAttributesJob.attributes[1].type` | Type of the second search attribute (Text, Keyword, Int, Double, Bool, Datetime, KeywordList)                                                                                                                                                                                                                        | `Keyword`                                                                                        |

### Job Cleanup Configuration

| Name                          | Description                                                                                                                                                                                                                                                                                                                                                                                      | Value |
| ----------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ----- |
| `config.jobCleanup.retention` | Retention window for every job type (CLEANUP_RETENTION): a whole number followed by m, h, d or w, at least 1h, for example 24h or 7d; "0" disables cleanup. A per-product retentionDays still overrides it for that product. Per-product retentionDays is deprecated and will be removed in a future breaking release, which also drops the implicit 30/14-day defaults used while this is null. | `nil` |

### Parse Job Cleanup

| Name                                    | Description                                                                                                                          | Value |
| --------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------ | ----- |
| `config.jobCleanup.parse.retentionDays` | Deprecated, use config.jobCleanup.retention: overrides it for parse jobs, in days; 0 disables. Removed in a future breaking release. | `nil` |
| `config.jobCleanup.parse.batchSize`     | Deprecated: ignored; removed in a future breaking release.                                                                           | `nil` |

### Extract Job Cleanup

| Name                                      | Description                                                                                                                            | Value |
| ----------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------- | ----- |
| `config.jobCleanup.extract.retentionDays` | Deprecated, use config.jobCleanup.retention: overrides it for extract jobs, in days; 0 disables. Removed in a future breaking release. | `nil` |
| `config.jobCleanup.extract.batchSize`     | Deprecated: ignored; removed in a future breaking release.                                                                             | `nil` |

### Classify Job Cleanup

| Name                                       | Description                                                                                                                             | Value |
| ------------------------------------------ | --------------------------------------------------------------------------------------------------------------------------------------- | ----- |
| `config.jobCleanup.classify.retentionDays` | Deprecated, use config.jobCleanup.retention: overrides it for classify jobs, in days; 0 disables. Removed in a future breaking release. | `nil` |
| `config.jobCleanup.classify.batchSize`     | Deprecated: ignored; removed in a future breaking release.                                                                              | `nil` |

### Common Configuration

| Name                | Description                                          | Value |
| ------------------- | ---------------------------------------------------- | ----- |
| `commonLabels`      | Labels to add to all deployed objects                | `{}`  |
| `commonAnnotations` | Annotations to add to all deployed objects           | `{}`  |
| `imagePullSecrets`  | Image pull secrets to use for the images string list | `[]`  |
| `extraObjects`      |                                                      | `[]`  |

### Frontend Configuration

| Name                                   | Description                                                                                                                      | Value                                             |
| -------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------- |
| `frontend.horizontalPodAutoscalerSpec` | HorizontalPodAutoScaler configuration                                                                                            | `{}`                                              |
| `frontend.replicas`                    | Fixed replica count for the Deployment. Leave null to use the Kubernetes default (1) or when horizontalPodAutoscalerSpec is set. | `nil`                                             |
| `frontend.command`                     | Override the container command (entrypoint)                                                                                      | `[]`                                              |
| `frontend.annotations`                 | Annotations added to the Frontend Deployment.                                                                                    | `{}`                                              |
| `frontend.image`                       | Frontend image                                                                                                                   | `docker.io/llamaindex/llamacloud-frontend:0.14.0` |
| `frontend.imagePullPolicy`             | Frontend image pull policy                                                                                                       | `IfNotPresent`                                    |
| `frontend.securityContext`             | Security context for the container                                                                                               | `{}`                                              |
| `frontend.serviceAccountAnnotations`   | Annotations to add to the service account                                                                                        | `{}`                                              |
| `frontend.nodeSelector`                | Node labels for pod assignment                                                                                                   | `{}`                                              |
| `frontend.tolerations`                 | Taints to tolerate on node assignment:                                                                                           | `[]`                                              |
| `frontend.affinity`                    | Pod scheduling constraints                                                                                                       | `{}`                                              |
| `frontend.topologySpreadConstraints`   | Topology Spread Constraints for frontend pods                                                                                    | `[]`                                              |
| `frontend.podAnnotations`              | Annotations to add to the resulting Pods of the Deployment.                                                                      | `{}`                                              |
| `frontend.podSecurityContext`          | Annotations to add to the resulting Pods of the Deployment.                                                                      | `{}`                                              |
| `frontend.resources`                   | Set container requests and limits for different resources like CPU or memory (essential for production workloads)                | `{}`                                              |
| `frontend.extraEnvVariables`           | Extra environment variables to add to Frontend pods                                                                              | `[]`                                              |
| `frontend.volumeMounts`                | List of volumeMounts that can be mounted by containers belonging to the pod                                                      | `[]`                                              |
| `frontend.volumes`                     | List of volumes that can be mounted by containers belonging to the pod                                                           | `[]`                                              |

### MCP Server Configuration

| Name                              | Description                                                                                                                           | Value                                       |
| --------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------- |
| `mcp.horizontalPodAutoscalerSpec` | HorizontalPodAutoScaler configuration                                                                                                 | `{}`                                        |
| `mcp.replicas`                    | Fixed replica count for the Deployment. Leave null to use the Kubernetes default (1) or when horizontalPodAutoscalerSpec is set.      | `nil`                                       |
| `mcp.command`                     | Override the container command (entrypoint)                                                                                           | `[]`                                        |
| `mcp.annotations`                 | Annotations added to the MCP Deployment.                                                                                              | `{}`                                        |
| `mcp.image`                       | MCP server image. Released from run-llama/mcp-llamaindex-ai, so the tag doesn't track appVersion and must name a tag published there. | `docker.io/llamaindex/llamacloud-mcp:0.1.0` |
| `mcp.imagePullPolicy`             | MCP image pull policy                                                                                                                 | `IfNotPresent`                              |
| `mcp.securityContext`             | Security context for the container                                                                                                    | `{}`                                        |
| `mcp.serviceAccountAnnotations`   | Annotations to add to the service account                                                                                             | `{}`                                        |
| `mcp.nodeSelector`                | Node labels for pod assignment                                                                                                        | `{}`                                        |
| `mcp.tolerations`                 | Taints to tolerate on node assignment:                                                                                                | `[]`                                        |
| `mcp.affinity`                    | Pod scheduling constraints                                                                                                            | `{}`                                        |
| `mcp.topologySpreadConstraints`   | Topology Spread Constraints for MCP pods                                                                                              | `[]`                                        |
| `mcp.podAnnotations`              | Annotations to add to the resulting Pods of the Deployment.                                                                           | `{}`                                        |
| `mcp.podSecurityContext`          | Annotations to add to the resulting Pods of the Deployment.                                                                           | `{}`                                        |
| `mcp.resources`                   | Set container requests and limits for different resources like CPU or memory (essential for production workloads)                     | `{}`                                        |
| `mcp.extraEnvVariables`           | Extra environment variables to add to MCP pods                                                                                        | `[]`                                        |
| `mcp.volumeMounts`                | List of volumeMounts that can be mounted by containers belonging to the pod                                                           | `[]`                                        |
| `mcp.volumes`                     | List of volumes that can be mounted by containers belonging to the pod                                                                | `[]`                                        |

### Backend Configuration

| Name                                         | Description                                                                                                                      | Value                                            |
| -------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------ |
| `backend.horizontalPodAutoscalerSpec`        | HorizontalPodAutoScaler configuration                                                                                            | `{}`                                             |
| `backend.replicas`                           | Fixed replica count for the Deployment. Leave null to use the Kubernetes default (1) or when horizontalPodAutoscalerSpec is set. | `nil`                                            |
| `backend.command`                            | Override the container command (entrypoint)                                                                                      | `[]`                                             |
| `backend.annotations`                        | Annotations added to the Backend Deployment.                                                                                     | `{}`                                             |
| `backend.image`                              | Backend image                                                                                                                    | `docker.io/llamaindex/llamacloud-backend:0.14.0` |
| `backend.imagePullPolicy`                    | Backend image pull policy                                                                                                        | `IfNotPresent`                                   |
| `backend.securityContext`                    | Security context for the container                                                                                               | `{}`                                             |
| `backend.serviceAccountAnnotations`          | Annotations to add to the service account                                                                                        | `{}`                                             |
| `backend.nodeSelector`                       | Node labels for pod assignment                                                                                                   | `{}`                                             |
| `backend.tolerations`                        | Taints to tolerate on node assignment:                                                                                           | `[]`                                             |
| `backend.affinity`                           | Pod scheduling constraints                                                                                                       | `{}`                                             |
| `backend.topologySpreadConstraints`          | Topology Spread Constraints for backend pods                                                                                     | `[]`                                             |
| `backend.podAnnotations`                     | Annotations to add to the resulting Pods of the Deployment.                                                                      | `{}`                                             |
| `backend.podSecurityContext`                 | Annotations to add to the resulting Pods of the Deployment.                                                                      | `{}`                                             |
| `backend.resources`                          | Set container requests and limits for different resources like CPU or memory (essential for production workloads)                | `{}`                                             |
| `backend.startupProbe.initialDelaySeconds`   | Seconds after container start before the first startup check                                                                     | `30`                                             |
| `backend.startupProbe.periodSeconds`         | Seconds between startup checks. The chart sets failureThreshold so the pod gets 480s to start.                                   | `15`                                             |
| `backend.readinessProbe.initialDelaySeconds` | Seconds after container start before the first readiness check                                                                   | `30`                                             |
| `backend.extraEnvVariables`                  | Extra environment variables to add to Backend pods                                                                               | `[]`                                             |
| `backend.volumeMounts`                       | List of volumeMounts that can be mounted by containers belonging to the pod                                                      | `[]`                                             |
| `backend.volumes`                            | List of volumes that can be mounted by containers belonging to the pod                                                           | `[]`                                             |

### LlamaParseModels Configuration

| Name                                             | Description                                                                                                                                                                       | Value            |
| ------------------------------------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------- |
| `llamaParseModels.horizontalPodAutoscalerSpec`   | HorizontalPodAutoScaler configuration                                                                                                                                             | `{}`             |
| `llamaParseModels.replicas`                      | Fixed replica count for the Deployment. Leave null to use the Kubernetes default (1) or when horizontalPodAutoscalerSpec is set.                                                  | `nil`            |
| `llamaParseModels.terminationGracePeriodSeconds` | Pod termination grace period in seconds. Allows the server to finish its 40-second drain and close native predictors.                                                             | `60`             |
| `llamaParseModels.command`                       | Override the container command (entrypoint)                                                                                                                                       | `[]`             |
| `llamaParseModels.annotations`                   | Annotations added to the LlamaParseModels Deployment.                                                                                                                             | `{}`             |
| `llamaParseModels.image`                         | All-in-one model server image. Leave empty to use docker.io/llamaindex/llamacloud-ocr-all-in-one:<chart appVersion>, with a -cpu tag suffix when config.parseModels.gpu is false. | `""`             |
| `llamaParseModels.imagePullPolicy`               | LlamaParseModels image pull policy                                                                                                                                                | `IfNotPresent`   |
| `llamaParseModels.securityContext`               | Security context for the container                                                                                                                                                | `{}`             |
| `llamaParseModels.serviceAccountAnnotations`     | Annotations to add to the service account                                                                                                                                         | `{}`             |
| `llamaParseModels.nodeSelector`                  | Node labels for pod assignment                                                                                                                                                    | `{}`             |
| `llamaParseModels.tolerations`                   | Taints to tolerate on node assignment:                                                                                                                                            | `[]`             |
| `llamaParseModels.affinity`                      | Pod scheduling constraints                                                                                                                                                        | `{}`             |
| `llamaParseModels.topologySpreadConstraints`     | Topology Spread Constraints for LlamaParseModels pods                                                                                                                             | `[]`             |
| `llamaParseModels.podAnnotations`                | Annotations to add to the resulting Pods of the Deployment.                                                                                                                       | `{}`             |
| `llamaParseModels.podSecurityContext`            | Security context for the pod                                                                                                                                                      | `{}`             |
| `llamaParseModels.resources`                     | Set container requests and limits for different resources like CPU or memory (essential for production workloads)                                                                 | `{}`             |
| `llamaParseModels.gpuResourceName`               | Kubernetes GPU resource name used when config.parseModels.gpu is true                                                                                                             | `nvidia.com/gpu` |
| `llamaParseModels.gpuCount`                      | Number of GPUs requested when config.parseModels.gpu is true                                                                                                                      | `1`              |
| `llamaParseModels.extraEnvVariables`             | Extra environment variables to add to LlamaParseModels pods                                                                                                                       | `[]`             |
| `llamaParseModels.volumeMounts`                  | List of volumeMounts that can be mounted by containers belonging to the pod                                                                                                       | `[]`             |
| `llamaParseModels.volumes`                       | List of volumes that can be mounted by containers belonging to the pod                                                                                                            | `[]`             |

### LlamaParseOcr Configuration

| Name                                          | Description                                                                                                                      | Value                                                   |
| --------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------- |
| `llamaParseOcr.horizontalPodAutoscalerSpec`   | HorizontalPodAutoScaler configuration                                                                                            | `{}`                                                    |
| `llamaParseOcr.replicas`                      | Fixed replica count for the Deployment. Leave null to use the Kubernetes default (1) or when horizontalPodAutoscalerSpec is set. | `nil`                                                   |
| `llamaParseOcr.terminationGracePeriodSeconds` | Pod termination grace period in seconds. Allows the server to finish its 40-second drain and close native predictors.            | `60`                                                    |
| `llamaParseOcr.command`                       | Override the container command (entrypoint)                                                                                      | `[]`                                                    |
| `llamaParseOcr.annotations`                   | Annotations added to the LlamaParseOcr Deployment.                                                                               | `{}`                                                    |
| `llamaParseOcr.image`                         | LlamaParseOcr image                                                                                                              | `docker.io/llamaindex/llamacloud-llamaparse-ocr:0.14.0` |
| `llamaParseOcr.imagePullPolicy`               | LlamaParseOcr image pull policy                                                                                                  | `IfNotPresent`                                          |
| `llamaParseOcr.securityContext`               | Security context for the container                                                                                               | `{}`                                                    |
| `llamaParseOcr.serviceAccountAnnotations`     | Annotations to add to the service account                                                                                        | `{}`                                                    |
| `llamaParseOcr.nodeSelector`                  | Node labels for pod assignment                                                                                                   | `{}`                                                    |
| `llamaParseOcr.tolerations`                   | Taints to tolerate on node assignment:                                                                                           | `[]`                                                    |
| `llamaParseOcr.affinity`                      | Pod scheduling constraints                                                                                                       | `{}`                                                    |
| `llamaParseOcr.topologySpreadConstraints`     | Topology Spread Constraints for LlamaParseOcr pods                                                                               | `[]`                                                    |
| `llamaParseOcr.podAnnotations`                | Annotations to add to the resulting Pods of the Deployment.                                                                      | `{}`                                                    |
| `llamaParseOcr.podSecurityContext`            | Annotations to add to the resulting Pods of the Deployment.                                                                      | `{}`                                                    |
| `llamaParseOcr.resources`                     | Set container requests and limits for different resources like CPU or memory (essential for production workloads)                | `{}`                                                    |
| `llamaParseOcr.gpuResourceName`               | Kubernetes GPU resource name used when config.parseOcr.gpu is true                                                               | `nvidia.com/gpu`                                        |
| `llamaParseOcr.gpuCount`                      | Number of GPUs requested when config.parseOcr.gpu is true                                                                        | `1`                                                     |
| `llamaParseOcr.extraEnvVariables`             | Extra environment variables to add to LlamaParseOcr pods                                                                         | `[]`                                                    |
| `llamaParseOcr.volumeMounts`                  | List of volumeMounts that can be mounted by containers belonging to the pod                                                      | `[]`                                                    |
| `llamaParseOcr.volumes`                       | List of volumes that can be mounted by containers belonging to the pod                                                           | `[]`                                                    |

### LlamaParse Layout Detection API Configuration

| Name                                                         | Description                                                                                                                      | Value          |
| ------------------------------------------------------------ | -------------------------------------------------------------------------------------------------------------------------------- | -------------- |
| `llamaParseLayoutDetectionApi.horizontalPodAutoscalerSpec`   | HorizontalPodAutoScaler configuration                                                                                            | `{}`           |
| `llamaParseLayoutDetectionApi.replicas`                      | Fixed replica count for the Deployment. Leave null to use the Kubernetes default (1) or when horizontalPodAutoscalerSpec is set. | `nil`          |
| `llamaParseLayoutDetectionApi.terminationGracePeriodSeconds` | Pod termination grace period in seconds. Allows the server to finish its 40-second drain and close native predictors.            | `60`           |
| `llamaParseLayoutDetectionApi.command`                       | Override the container command (entrypoint)                                                                                      | `[]`           |
| `llamaParseLayoutDetectionApi.annotations`                   | Annotations added to the LlamaParseLayoutDetectionApi Deployment.                                                                | `{}`           |
| `llamaParseLayoutDetectionApi.image`                         | Layout V3 image behind the canonical Layout component                                                                            | `""`           |
| `llamaParseLayoutDetectionApi.imagePullPolicy`               | LlamaParseLayoutDetectionApi image pull policy                                                                                   | `IfNotPresent` |
| `llamaParseLayoutDetectionApi.securityContext`               | Security context for the container                                                                                               | `{}`           |
| `llamaParseLayoutDetectionApi.serviceAccountAnnotations`     | Annotations to add to the service account                                                                                        | `{}`           |
| `llamaParseLayoutDetectionApi.nodeSelector`                  | Node labels for pod assignment                                                                                                   | `{}`           |
| `llamaParseLayoutDetectionApi.tolerations`                   | Taints to tolerate on node assignment:                                                                                           | `[]`           |
| `llamaParseLayoutDetectionApi.affinity`                      | Pod scheduling constraints                                                                                                       | `{}`           |
| `llamaParseLayoutDetectionApi.topologySpreadConstraints`     | Topology Spread Constraints for LlamaParseLayoutDetectionApi pods                                                                | `[]`           |
| `llamaParseLayoutDetectionApi.podAnnotations`                | Annotations to add to the resulting Pods of the Deployment.                                                                      | `{}`           |
| `llamaParseLayoutDetectionApi.podSecurityContext`            | Annotations to add to the resulting Pods of the Deployment.                                                                      | `{}`           |
| `llamaParseLayoutDetectionApi.resources`                     | Set container requests and limits for different resources like CPU or memory (essential for production workloads)                | `{}`           |
| `llamaParseLayoutDetectionApi.extraEnvVariables`             | Extra environment variables to add to LlamaParseLayoutDetectionApi pods                                                          | `[]`           |
| `llamaParseLayoutDetectionApi.volumeMounts`                  | List of volumeMounts that can be mounted by containers belonging to the pod                                                      | `[]`           |
| `llamaParseLayoutDetectionApi.volumes`                       | List of volumes that can be mounted by containers belonging to the pod                                                           | `[]`           |

### LlamaParse Form Field Detection API Configuration

| Name                                                          | Description                                                                                                                      | Value            |
| ------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------- | ---------------- |
| `llamaParseFormFieldDetectionApi.horizontalPodAutoscalerSpec` | HorizontalPodAutoScaler configuration                                                                                            | `{}`             |
| `llamaParseFormFieldDetectionApi.replicas`                    | Fixed replica count for the Deployment. Leave null to use the Kubernetes default (1) or when horizontalPodAutoscalerSpec is set. | `nil`            |
| `llamaParseFormFieldDetectionApi.command`                     | Override the container command (entrypoint)                                                                                      | `[]`             |
| `llamaParseFormFieldDetectionApi.annotations`                 | Annotations added to the llamaParseFormFieldDetectionApi Deployment.                                                             | `{}`             |
| `llamaParseFormFieldDetectionApi.image`                       | Form field detection image                                                                                                       | `""`             |
| `llamaParseFormFieldDetectionApi.imagePullPolicy`             | llamaParseFormFieldDetectionApi image pull policy                                                                                | `IfNotPresent`   |
| `llamaParseFormFieldDetectionApi.securityContext`             | Security context for the container                                                                                               | `{}`             |
| `llamaParseFormFieldDetectionApi.serviceAccountAnnotations`   | Annotations to add to the service account                                                                                        | `{}`             |
| `llamaParseFormFieldDetectionApi.nodeSelector`                | Node labels for pod assignment                                                                                                   | `{}`             |
| `llamaParseFormFieldDetectionApi.tolerations`                 | Taints to tolerate on node assignment:                                                                                           | `[]`             |
| `llamaParseFormFieldDetectionApi.affinity`                    | Pod scheduling constraints                                                                                                       | `{}`             |
| `llamaParseFormFieldDetectionApi.topologySpreadConstraints`   | Topology Spread Constraints for llamaParseFormFieldDetectionApi pods                                                             | `[]`             |
| `llamaParseFormFieldDetectionApi.podAnnotations`              | Annotations to add to the resulting Pods of the Deployment.                                                                      | `{}`             |
| `llamaParseFormFieldDetectionApi.podSecurityContext`          | Annotations to add to the resulting Pods of the Deployment.                                                                      | `{}`             |
| `llamaParseFormFieldDetectionApi.resources`                   | Set container requests and limits for different resources like CPU or memory (essential for production workloads)                | `{}`             |
| `llamaParseFormFieldDetectionApi.gpuResourceName`             | Kubernetes GPU resource name used when config.parseFormFieldDetection.gpu is true                                                | `nvidia.com/gpu` |
| `llamaParseFormFieldDetectionApi.gpuCount`                    | Number of GPUs requested when config.parseFormFieldDetection.gpu is true                                                         | `1`              |
| `llamaParseFormFieldDetectionApi.extraEnvVariables`           | Extra environment variables to add to llamaParseFormFieldDetectionApi pods                                                       | `[]`             |
| `llamaParseFormFieldDetectionApi.volumeMounts`                | List of volumeMounts that can be mounted by containers belonging to the pod                                                      | `[]`             |
| `llamaParseFormFieldDetectionApi.volumes`                     | List of volumes that can be mounted by containers belonging to the pod                                                           | `[]`             |

### Temporal Workloads Configuration

| Name                                                                   | Description                                                                                                                                                                                         | Value                                               |
| ---------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------- |
| `temporalWorkloads.llamaParse.horizontalPodAutoscalerSpec`             | HorizontalPodAutoScaler configuration                                                                                                                                                               | `{}`                                                |
| `temporalWorkloads.llamaParse.replicas`                                | Fixed replica count for the Deployment. Leave null to use the Kubernetes default (1) or when horizontalPodAutoscalerSpec is set.                                                                    | `nil`                                               |
| `temporalWorkloads.llamaParse.command`                                 | Override the container command (entrypoint)                                                                                                                                                         | `[]`                                                |
| `temporalWorkloads.llamaParse.annotations`                             | Annotations added to the temporal llamaparse Deployment.                                                                                                                                            | `{}`                                                |
| `temporalWorkloads.llamaParse.image`                                   | temporal llamaparse image                                                                                                                                                                           | `docker.io/llamaindex/llamacloud-llamaparse:0.14.0` |
| `temporalWorkloads.llamaParse.imagePullPolicy`                         | temporal llamaparse image pull policy                                                                                                                                                               | `IfNotPresent`                                      |
| `temporalWorkloads.llamaParse.securityContext`                         | Security context for the container                                                                                                                                                                  | `{}`                                                |
| `temporalWorkloads.llamaParse.serviceAccountAnnotations`               | Annotations to add to the service account                                                                                                                                                           | `{}`                                                |
| `temporalWorkloads.llamaParse.nodeSelector`                            | Node labels for pod assignment                                                                                                                                                                      | `{}`                                                |
| `temporalWorkloads.llamaParse.tolerations`                             | Taints to tolerate on node assignment:                                                                                                                                                              | `[]`                                                |
| `temporalWorkloads.llamaParse.affinity`                                | Pod scheduling constraints                                                                                                                                                                          | `{}`                                                |
| `temporalWorkloads.llamaParse.topologySpreadConstraints`               | Topology Spread Constraints for temporal llamaparse pods                                                                                                                                            | `[]`                                                |
| `temporalWorkloads.llamaParse.podAnnotations`                          | Annotations to add to the resulting Pods of the Deployment.                                                                                                                                         | `{}`                                                |
| `temporalWorkloads.llamaParse.podSecurityContext`                      | Annotations to add to the resulting Pods of the Deployment.                                                                                                                                         | `{}`                                                |
| `temporalWorkloads.llamaParse.resources`                               | Set container requests and limits for different resources like CPU or memory (essential for production workloads)                                                                                   | `{}`                                                |
| `temporalWorkloads.llamaParse.extraEnvVariables`                       | Extra environment variables to add to temporal llamaparse pods                                                                                                                                      | `[]`                                                |
| `temporalWorkloads.llamaParse.volumeMounts`                            | List of volumeMounts that can be mounted by containers belonging to the pod                                                                                                                         | `[]`                                                |
| `temporalWorkloads.llamaParse.volumes`                                 | List of volumes that can be mounted by containers belonging to the pod                                                                                                                              | `[]`                                                |
| `temporalWorkloads.llamaParse.terminationGracePeriodSeconds`           | Pod termination grace period. Must outlive the worker's SIGTERM drain (up to 14m of in-flight parse activities, forced exit at 15m); shorter values SIGKILL the worker mid-parse on every scale-in. | `960`                                               |
| `temporalWorkloads.llamaParseQuarantine.horizontalPodAutoscalerSpec`   | HorizontalPodAutoScaler configuration                                                                                                                                                               | `{}`                                                |
| `temporalWorkloads.llamaParseQuarantine.replicas`                      | Fixed replica count for the Deployment. Leave null to use the Kubernetes default (1) or when horizontalPodAutoscalerSpec is set.                                                                    | `nil`                                               |
| `temporalWorkloads.llamaParseQuarantine.command`                       | Override the container command (entrypoint)                                                                                                                                                         | `[]`                                                |
| `temporalWorkloads.llamaParseQuarantine.annotations`                   | Annotations added to the temporal llamaparse quarantine Deployment.                                                                                                                                 | `{}`                                                |
| `temporalWorkloads.llamaParseQuarantine.image`                         | temporal llamaparse quarantine image                                                                                                                                                                | `docker.io/llamaindex/llamacloud-llamaparse:0.14.0` |
| `temporalWorkloads.llamaParseQuarantine.imagePullPolicy`               | temporal llamaparse quarantine image pull policy                                                                                                                                                    | `IfNotPresent`                                      |
| `temporalWorkloads.llamaParseQuarantine.securityContext`               | Security context for the container                                                                                                                                                                  | `{}`                                                |
| `temporalWorkloads.llamaParseQuarantine.serviceAccountAnnotations`     | Annotations to add to the service account                                                                                                                                                           | `{}`                                                |
| `temporalWorkloads.llamaParseQuarantine.nodeSelector`                  | Node labels for pod assignment                                                                                                                                                                      | `{}`                                                |
| `temporalWorkloads.llamaParseQuarantine.tolerations`                   | Taints to tolerate on node assignment:                                                                                                                                                              | `[]`                                                |
| `temporalWorkloads.llamaParseQuarantine.affinity`                      | Pod scheduling constraints                                                                                                                                                                          | `{}`                                                |
| `temporalWorkloads.llamaParseQuarantine.topologySpreadConstraints`     | Topology Spread Constraints for temporal llamaparse quarantine pods                                                                                                                                 | `[]`                                                |
| `temporalWorkloads.llamaParseQuarantine.podAnnotations`                | Annotations to add to the resulting Pods of the Deployment.                                                                                                                                         | `{}`                                                |
| `temporalWorkloads.llamaParseQuarantine.podSecurityContext`            | Annotations to add to the resulting Pods of the Deployment.                                                                                                                                         | `{}`                                                |
| `temporalWorkloads.llamaParseQuarantine.resources`                     | Set container requests and limits for different resources like CPU or memory (essential for production workloads)                                                                                   | `{}`                                                |
| `temporalWorkloads.llamaParseQuarantine.extraEnvVariables`             | Extra environment variables to add to temporal llamaparse quarantine pods                                                                                                                           | `[]`                                                |
| `temporalWorkloads.llamaParseQuarantine.volumeMounts`                  | List of volumeMounts that can be mounted by containers belonging to the pod                                                                                                                         | `[]`                                                |
| `temporalWorkloads.llamaParseQuarantine.volumes`                       | List of volumes that can be mounted by containers belonging to the pod                                                                                                                              | `[]`                                                |
| `temporalWorkloads.llamaParseQuarantine.terminationGracePeriodSeconds` | Pod termination grace period. Same drain semantics as temporalWorkloads.llamaParse.terminationGracePeriodSeconds.                                                                                   | `960`                                               |

### Temporal Workers Configuration

| Name                                                                                | Description                                                                                                       | Value                                            |
| ----------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------- | ------------------------------------------------ |
| `temporalWorkloads.workers.temporal-jobs-worker.horizontalPodAutoscalerSpec`        | HorizontalPodAutoScaler configuration                                                                             | `{}`                                             |
| `temporalWorkloads.workers.temporal-jobs-worker.annotations`                        | Annotations added to the temporal-jobs-worker Deployment.                                                         | `{}`                                             |
| `temporalWorkloads.workers.temporal-jobs-worker.image`                              | Frontend image                                                                                                    | `docker.io/llamaindex/llamacloud-backend:0.14.0` |
| `temporalWorkloads.workers.temporal-jobs-worker.imagePullPolicy`                    | Frontend image pull policy                                                                                        | `IfNotPresent`                                   |
| `temporalWorkloads.workers.temporal-jobs-worker.command`                            | Command to run in the container                                                                                   | `[]`                                             |
| `temporalWorkloads.workers.temporal-jobs-worker.securityContext`                    | Security context for the container                                                                                | `{}`                                             |
| `temporalWorkloads.workers.temporal-jobs-worker.serviceAccountAnnotations`          | Annotations to add to the service account                                                                         | `{}`                                             |
| `temporalWorkloads.workers.temporal-jobs-worker.nodeSelector`                       | Node labels for pod assignment                                                                                    | `{}`                                             |
| `temporalWorkloads.workers.temporal-jobs-worker.tolerations`                        | Taints to tolerate on node assignment:                                                                            | `[]`                                             |
| `temporalWorkloads.workers.temporal-jobs-worker.affinity`                           | Pod scheduling constraints                                                                                        | `{}`                                             |
| `temporalWorkloads.workers.temporal-jobs-worker.topologySpreadConstraints`          | Topology Spread Constraints for temporal-jobs-worker pods                                                         | `[]`                                             |
| `temporalWorkloads.workers.temporal-jobs-worker.podAnnotations`                     | Annotations to add to the resulting Pods of the Deployment.                                                       | `{}`                                             |
| `temporalWorkloads.workers.temporal-jobs-worker.podSecurityContext`                 | Annotations to add to the resulting Pods of the Deployment.                                                       | `{}`                                             |
| `temporalWorkloads.workers.temporal-jobs-worker.resources`                          | Set container requests and limits for different resources like CPU or memory (essential for production workloads) | `{}`                                             |
| `temporalWorkloads.workers.temporal-jobs-worker.startupProbe.initialDelaySeconds`   | Seconds after container start before the first startup check                                                      | `30`                                             |
| `temporalWorkloads.workers.temporal-jobs-worker.startupProbe.periodSeconds`         | Seconds between startup checks. The chart sets failureThreshold so the pod gets 480s to start.                    | `15`                                             |
| `temporalWorkloads.workers.temporal-jobs-worker.readinessProbe.initialDelaySeconds` | Seconds after container start before the first readiness check                                                    | `30`                                             |
| `temporalWorkloads.workers.temporal-jobs-worker.extraEnvVariables`                  | Extra environment variables to add to temporal-jobs-worker pods                                                   | `[]`                                             |
| `temporalWorkloads.workers.temporal-jobs-worker.volumeMounts`                       | List of volumeMounts that can be mounted by containers belonging to the pod                                       | `[]`                                             |
| `temporalWorkloads.workers.temporal-jobs-worker.volumes`                            | List of volumes that can be mounted by containers belonging to the pod                                            | `[]`                                             |
