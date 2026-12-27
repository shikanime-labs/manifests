# honcho

Honcho conversational memory server (ghcr.io/plastic-labs/honcho) on :8000,
scaled by an HPA (CPU 70%, 1-3 replicas). DB_* credentials come from the
honcho-postgres secret and build a psycopg connection to
`honcho-rw.shikanime-postgres.svc.cluster.local:5432`; an alembic init container
migrates the schema before the app starts. Netpol admits only hermes-agent pods
and vmagent.

## Layout

- `base/` — Deployment (health probes), Service (:8000), HTTPRoutes,
  NetworkPolicy, VPA.
- `components/monitoring/` — scrape, alerts, dashboard, NetworkPolicy for
  vmagent.
- `components/postgres/` — the database in `honcho-postgres` over TLS, and the
  init containers that migrate its schema and create the embedding indexes.
- `overlays/nishir/` — Certificate, Gateway, both components, the `honcho-env`
  Secret.
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, tailnet hostname, and
  `config.toml`.
