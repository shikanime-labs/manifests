# mautrix-googlechat-postgres

PostgreSQL backing mautrix-googlechat (postgres:19.0, port :5432); the bridge
manifests are already wired to it. Credentials come from the
`mautrix-googlechat-postgres-env` basic-auth Secret with keys
`database`/`username`/`password`; data sits on the 1Gi `data`
volumeClaimTemplate. Only the mautrix-googlechat pod may connect
(NetworkPolicy).

## Layout

- `base/` — netpol.yaml, sts.yaml, svc.yaml, vpa.yaml.
- `overlays/nishir/` — namespace, the `mautrix-googlechat-postgres-env`
  basic-auth Secret from `mautrix-googlechat-postgres-env/.enc.env`.
