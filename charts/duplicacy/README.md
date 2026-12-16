# Duplicacy Helm Chart

This chart packages the full Duplicacy stack for Kubernetes:

- A Kubernetes `CronJob` that runs `run-parts /etc/periodic/daily` once per schedule using `drumsergio/duplicacy-container`
- An optional `duplicacy-exporter` Deployment that exposes Prometheus metrics and can tail the same log file
- An optional, generic Web UI pod so operators can bring their preferred Duplicacy UI wrapper if they want one

## Design Notes

- The backup image is run as a one-shot Kubernetes Job. The chart does not daemonize `crond` inside the backup pod.
- The exporter defaults to `MODE=log_tail` and reads `cron.logFile`.
- The Web UI is disabled by default and intentionally generic so the chart does not hardcode an unofficial UI image.
- You can provide Duplicacy scripts from either existing PVCs or ConfigMaps mounted at `/config` and `/etc/periodic`.
- `sharedLogs` assumes an RWX-capable storage class by default because the CronJob pod and exporter may run on different nodes.

## Before Installing

You still need Duplicacy repository configuration and daily wrapper scripts. The chart does not generate those for you.

Typical inputs:

- `/config`: `dual-executor.sh`, `config-s3.sh`, and any supporting scripts
- `/etc/periodic/daily`: one wrapper script per backup target

## Minimal Example

```yaml
cron:
  schedule: "0 2 * * *"
  config:
    configMapName: duplicacy-config
  periodic:
    configMapName: duplicacy-periodic
  storage:
    endpoint: s3.example.com:9000
    bucket: duplicacy
    region: us-east-1
  credentials:
    APPDATA:
      s3Id: access-key
      s3Secret: secret-key
      password: repo-password
  env:
    host: nas   # also the machine label on the exporter's metrics

sharedLogs:
  enabled: true

exporter:
  enabled: true
  serviceMonitor:
    enabled: true
  prometheusRule:
    enabled: true
```

Install with:

```bash
helm repo add duplicacy https://geiserx.github.io/duplicacy-container
helm upgrade --install duplicacy duplicacy/duplicacy -f my-values.yaml
```

## Optional Web UI Example

```yaml
web:
  enabled: true
  image:
    repository: saspus/duplicacy-web
    tag: 1.0.0
  ingress:
    enabled: true
    hosts:
      - host: duplicacy.example.com
        paths:
          - path: /
            pathType: Prefix
```

The Web UI block stays generic on purpose:

- Set `web.image.*` yourself when enabling it
- Mounts `/config` on a PVC and gives `/logs` and `/cache` ephemeral storage by default
- Lets you pass extra env, envFrom, volumes, mounts, ingress, and resource settings

## Useful Values

- `cron.config.*`: mount `/config` from a PVC or ConfigMap
- `cron.periodic.*`: mount daily wrapper scripts, typically at `/etc/periodic/daily`
- The default `cron.periodic.mountPath` is `/etc/periodic/daily`, which makes ConfigMap-based wrapper scripts work out of the box
- `cron.existingSecret`: reuse a pre-created Secret instead of rendering one from values
- `cron.extraEnvFrom`: bring in External Secrets or other ConfigMaps
- `cron.timeZone`: pin the CronJob to an explicit timezone instead of relying on cluster defaults; this field requires a Kubernetes version that supports CronJob time zones
- `sharedLogs.existingClaim`: use an existing PVC for `LOG_FILE` mode
- `sharedLogs.accessModes`: keep `ReadWriteMany` unless you are intentionally constraining both workloads to the same node
- `exporter.machineName`: the `machine` label on backup metrics. In `log_tail` mode the exporter drops backup metrics until this label resolves, so the chart falls back to `cron.env.host` when it is empty
- `exporter.snapshotId`: the snapshot id for stock `duplicacy backup` logs without section headers or `DUPLICACY_META` lines
- `exporter.persistence.*`: where the exporter keeps its metric state (`/data`). Off by default: an `emptyDir` keeps state across container restarts only. Turn it on (or set `existingClaim`) so "last backup" values survive pod rescheduling
- `exporter.storageHostMap`: map raw storage hosts/IPs to friendly labels in metrics
- `exporter.tailscaleDomain`: optional friendly domain suffix for exporter labels; left empty by default
- `web.persistence.config.*`: keep Web UI config on a PVC while leaving logs/cache ephemeral unless you override them

## Monitoring

- Metrics endpoint: `/metrics`
- Health endpoint: `/health`
- Optional Prometheus Operator integration via `exporter.serviceMonitor.enabled`
- Optional alerts via `exporter.prometheusRule.enabled`: `DuplicacyBackupFailed` (last exit code is not 0), `DuplicacyBackupStale` (no success in `exporter.prometheusRule.staleAfterSeconds`, 26 hours by default) and `DuplicacyBackupSkippedFiles` (Duplicacy exits 0 when it cannot read some files). The rules match the `namespace` and `service` labels the ServiceMonitor adds, so enable both. Add your own rules with `exporter.prometheusRule.extraRules`
- In `webhook` mode, point the Duplicacy Web UI report URL at `http://<release>-duplicacy-exporter.<namespace>.svc:9750/webhook`; the install notes print the exact URL

## Security Defaults

- The exporter runs as UID 65534 with a read-only root filesystem, no Linux capabilities and the `RuntimeDefault` seccomp profile. It only reads `/logs` and writes `/data`
- No pod mounts a service account token: none of the workloads talk to the Kubernetes API
- The backup Job keeps the image defaults (root), because it must read the files it backs up. Tighten `cron.podSecurityContext` and `cron.securityContext` if your sources allow it
- Deployments with a `ReadWriteOnce` PVC (the Web UI config, the exporter state) use the `Recreate` strategy, so an upgrade does not wait on a volume the old pod still holds

## Useful tools & discounts

If you are setting up off-site backups, these tools and discounts pair well with duplicacy-container:

- **[pCloud](https://partner.pcloud.com/r/159820)** — encrypted cloud storage with lifetime plans, an off-site target for small, infrequent Duplicacy backups over WebDAV (WebDAV is not recommended for large or frequent backups).
- **[Hostinger VPS](https://www.hostinger.com/vps-hosting?REFERRALCODE=ZETQINFOOMAB)** — a Linux VPS to run your Kubernetes or Docker backup stack; **up to 20% off** your first 12+ month plan (code `ZETQINFOOMAB`).
- **[CashPilot](https://github.com/GeiserX/CashPilot)** — another project by the same author: a self-hosted dashboard that puts idle homelab hardware to work.
- More tools and discounts across GeiserX projects: **[geiserx.github.io/referrals](https://geiserx.github.io/referrals/)**.

<sub>Some links above may be affiliate links — if you use them, the author may earn a small commission at no extra cost to you, which helps keep this project maintained. Direct support: [GitHub Sponsors](https://github.com/sponsors/geiserx) · [Buy Me a Coffee](https://www.buymeacoffee.com/geiser).</sub>
