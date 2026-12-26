# Prowlarr Postgres

PostgreSQL backing prowlarr (postgres:19.0, port :5432); the prowlarr manifests
are already wired to it via `PROWLARR__POSTGRES__HOST`. Credentials come from
the `prowlarr-postgres-env` basic-auth Secret with keys database, username,
and password; `init.sql` adds the `prowlarr-log` database for its event log.
Data sits on the 2Gi `data` volumeClaimTemplate. Only the prowlarr pod may
connect (NetworkPolicy).

## Layout

- `base/` — StatefulSet, Service, NetworkPolicy, VPA, init.sql ConfigMap.
- `overlays/nishir/` — namespace, `prowlarr-postgres-env` SOPS basic-auth
  secret generator, `prowlarr` labels.
