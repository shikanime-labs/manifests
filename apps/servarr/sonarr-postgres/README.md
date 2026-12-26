# sonarr-postgres

PostgreSQL backing sonarr (postgres:19.0, port :5432); the sonarr manifests
are already wired to it via `SONARR__POSTGRES__HOST`. Credentials come from
the `sonarr-postgres-env` basic-auth Secret, whose keys database, username
and password feed POSTGRES_DB, POSTGRES_USER and POSTGRES_PASSWORD; `init.sql`
adds the `sonarr-log` database for its event log. Data sits on the 2Gi `data`
volumeClaimTemplate. Only the sonarr pod may connect (NetworkPolicy).

## Layout

- `base/` — StatefulSet, Service, NetworkPolicy, VPA and the `sonarr-postgres`
  ConfigMap holding `init.sql`.
- `overlays/nishir/` — the `sonarr-postgres-env` basic-auth Secret and
  `part-of: sonarr` labels.
