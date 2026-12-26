# authelia-postgres

PostgreSQL backing authelia (postgres:19.0, port :5432) so authelia can move
off SQLite and later run HA. Credentials come from the `authelia-postgres-env`
basic-auth Secret with keys database, username, and password; data sits on the
512Mi `data` volumeClaimTemplate. Only the authelia pod may connect
(NetworkPolicy).

## Layout

- `base/` — sts.yaml, svc.yaml, netpol.yaml, vpa.yaml.
- `overlays/nishir/` — namespace and the `authelia-postgres-env` basic-auth
  Secret from `authelia-postgres-env/.enc.env`.
