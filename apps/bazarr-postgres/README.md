# Bazarr Postgres

PostgreSQL backing bazarr (postgres:19.0, port :5432) so bazarr can move off
SQLite. Credentials come from the `bazarr-postgres-env` basic-auth Secret with
keys database, username, and password; data sits on the 512Mi `data`
volumeClaimTemplate. Only the bazarr pod may connect (NetworkPolicy).

## Layout

- `base/` — sts.yaml, svc.yaml, netpol.yaml, vpa.yaml.
- `overlays/nishir/` — the `bazarr-postgres-env` basic-auth Secret generator.
