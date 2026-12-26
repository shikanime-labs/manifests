# forgejo-postgres

PostgreSQL backing forgejo (postgres:19.0, port :5432) so forgejo can move off
SQLite. Credentials come from the `forgejo-postgres-env` basic-auth Secret
(database, username, password); data sits on the 4Gi `data`
volumeClaimTemplate. Only the forgejo pod may connect (NetworkPolicy).

## Layout

- `base/` — sts.yaml, svc.yaml, netpol.yaml, vpa.yaml.
- `overlays/nishir/` — the `forgejo-postgres-env` basic-auth Secret generator.
