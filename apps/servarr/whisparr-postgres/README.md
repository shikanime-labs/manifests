# whisparr-postgres

PostgreSQL backing whisparr (postgres:19.0, port :5432); the whisparr
manifests are already wired to it via `WHISPARR__POSTGRES__HOST`. Credentials
come from the `whisparr-postgres-env` basic-auth Secret, whose keys database,
username and password feed POSTGRES_DB, POSTGRES_USER and POSTGRES_PASSWORD;
`init.sql` adds the `whisparr-log` database for its event log. Data sits on
the 2Gi `data` volumeClaimTemplate. Only the whisparr pod may connect
(NetworkPolicy).

## Layout

- `base/` — StatefulSet, Service, NetworkPolicy, VPA and the
  `whisparr-postgres` ConfigMap holding `init.sql`.
- `overlays/nishir/` — the `whisparr-postgres-env` basic-auth Secret and
  `part-of: whisparr` labels.
