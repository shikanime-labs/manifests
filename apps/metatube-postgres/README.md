# Metatube Postgres

PostgreSQL shared by the metatube replicas (postgres:19.0, port :5432).
Credentials come from the `metatube-postgres-env` basic-auth Secret with keys
database, username, and password; data sits on the 512Mi `data`
volumeClaimTemplate.
Only the metatube pods may connect (NetworkPolicy).

## Layout

- `base/` — StatefulSet, Service, NetworkPolicy, VPA.
- `overlays/nishir/` — namespace, `metatube-postgres-env` SOPS basic-auth secret
  generator, `metatube` labels.
