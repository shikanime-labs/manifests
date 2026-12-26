# Honcho

Honcho conversational memory server (ghcr.io/plastic-labs/honcho) on :8000,
static `replicas: 2`; the only autoscaler is the VPA. DB_* credentials come
from the `honcho-postgres-env` secret and build a psycopg connection to
`honcho-postgres.shikanime.svc.cluster.local:5432`; an alembic init container
migrates the schema before the app starts. Netpol admits only hermes-agent pods
and vmagent.

## Layout

- `base/` — Deployment (alembic-upgrade initContainer, health probes), Service
  (:8000), HTTPRoute, VPA, netpol.
- `components/monitoring/` — VMServiceScrape on /metrics.
- `overlays/nishir/` — namespace, SOPS env Secret, monitoring component.
- `overlays/nishir-tailnet/` — tailscale EnvoyProxy + GatewayClass,
  config.toml ConfigMap, labels, HTTPRoute hostname appends for
  `honcho-gateway.taila659a.ts.net`.
