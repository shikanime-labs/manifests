# Honcho

Honcho conversational memory server (ghcr.io/plastic-labs/honcho) on :8000,
scaled by an HPA (CPU 70%, 1-3 replicas). DB_* credentials come from the
`honcho-postgres-app` Secret and build a psycopg connection to
`honcho-rw.shikanime-postgres.svc.cluster.local:5432`; an alembic init container
migrates the schema before the app starts. Netpol admits only hermes-agent pods
and vmagent.

## Layout

- `base/` — Deployment (alembic-upgrade initContainer, health probes), Service
  (:8000), HTTPRoute, VPA, netpol.
- `components/monitoring/` — VMServiceScrape on /metrics.
- `components/postgres/` — Postgres credentials and TLS mounts for the app
  and init containers, embedding-index setup, alembic upgrade, and image pin.
- `overlays/nishir/` — namespace, certificate and Gateway, monitoring and
  postgres components, route patches, and SOPS secret generators.
- `overlays/nishir-tailnet/` — tailscale EnvoyProxy + GatewayClass,
  config.toml ConfigMap, labels, HTTPRoute hostname appends for
  `honcho-gateway.taila659a.ts.net`.
