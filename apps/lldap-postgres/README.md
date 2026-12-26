# Lldap Postgres

PostgreSQL backing lldap (postgres:19.0, port :5432) so lldap can move off
SQLite and run HA. Credentials come from the `lldap-postgres-env` basic-auth
Secret with keys database, username, and password; data sits on the 512Mi
`data` volumeClaimTemplate.
Only the lldap pods may connect (NetworkPolicy).

## Layout

- `base/` — sts.yaml, svc.yaml, netpol.yaml, vpa.yaml.
- `overlays/nishir/` — secretGenerator `lldap-postgres-env` from
  `lldap-postgres-env/.enc.env`.
