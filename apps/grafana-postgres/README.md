# Grafana Postgres

PostgreSQL backing grafana (postgres:19.0, port :5432) so grafana can move off
SQLite and run HA. Credentials come from the `grafana-postgres-env` basic-auth
Secret with keys database, username, and password; data sits on the 512Mi
`data` volumeClaimTemplate. Only the grafana pods may connect (NetworkPolicy).

## Layout

- `base/` — netpol.yaml, sts.yaml, svc.yaml, vpa.yaml.
- `overlays/nishir/` — namespace monitoring-system, `grafana-postgres-env`
  secretGenerator from `grafana-postgres-env/.enc.env`.
