# Radarr Postgres

PostgreSQL backing radarr (postgres:19.0, port :5432); the radarr manifests
are already wired to it via `RADARR__POSTGRES__HOST`. Credentials come from
the `radarr-postgres-env` basic-auth Secret, whose keys database, username
and password feed POSTGRES_DB, POSTGRES_USER and POSTGRES_PASSWORD; `init.sql`
adds the `radarr-log` database for its event log. Data sits on the 2Gi `data`
volumeClaimTemplate. Only the radarr pod may connect (NetworkPolicy).

## Layout

- `base/` — StatefulSet, Service, NetworkPolicy, VPA and the `radarr-postgres`
  ConfigMap holding `init.sql`.
- `overlays/nishir/` — the `radarr-postgres-env` basic-auth Secret and
  `part-of: radarr` labels.
