# Seerr Postgres

PostgreSQL backing seerr (postgres:19.0, port :5432) so seerr can move off
SQLite. Credentials come from the `seerr-postgres-env` basic-auth Secret with
keys database, username, and password; data sits on the 512Mi `data`
volumeClaimTemplate.
Only the seerr pod may connect (NetworkPolicy).

## Layout

- `base/` — StatefulSet, Service, NetworkPolicy, VPA.
- `overlays/nishir/` — namespace + `seerr-postgres-env` Secret from
  `seerr-postgres-env/.enc.env`.
