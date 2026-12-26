# synapse-postgres

PostgreSQL backing synapse (postgres:19.0, port :5432) so synapse can move
off SQLite. It is created with UTF-8 and the C locale, which synapse requires.
Credentials come from the `synapse-postgres-env` basic-auth Secret (database,
username, password); data sits on the 32Gi `data` volumeClaimTemplate. Only the
synapse pod may connect (NetworkPolicy).

## Layout

- `base/` — kustomization.yaml, netpol.yaml, sts.yaml, svc.yaml, vpa.yaml.
- `overlays/nishir/` — kustomization.yaml with the `synapse-postgres-env`
  secretGenerator reading `synapse-postgres-env/.enc.env`.
