# Mautrix Slack Postgres

PostgreSQL backing mautrix-slack (postgres:19.0, port :5432); the bridge
manifests are already wired to it. Credentials come from the
`mautrix-slack-postgres-env` basic-auth Secret with keys
`database`/`username`/`password`; data sits on the 1Gi `data`
volumeClaimTemplate. Only the mautrix-slack pod may connect (NetworkPolicy).

## Layout

- `base/` — netpol.yaml, sts.yaml, svc.yaml, vpa.yaml.
- `overlays/nishir/` — namespace, the `mautrix-slack-postgres-env`
  basic-auth Secret from `mautrix-slack-postgres-env/.enc.env`.
