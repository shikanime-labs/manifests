# Vaultwarden Postgres

PostgreSQL backing vaultwarden (postgres:19.0, port :5432) so vaultwarden can
move off SQLite. Credentials come from the `vaultwarden-postgres-env`
basic-auth Secret (database, username, password); data sits on the 512Mi
`data` volumeClaimTemplate. Only the vaultwarden pod may connect
(NetworkPolicy).

## Layout

- `base/` — kustomization.yaml, netpol.yaml, sts.yaml, svc.yaml, vpa.yaml.
- `overlays/nishir/` — kustomization.yaml with the `vaultwarden-postgres-env`
  secretGenerator reading `vaultwarden-postgres-env/.enc.env`.
