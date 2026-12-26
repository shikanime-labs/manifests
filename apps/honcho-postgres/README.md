# Honcho Postgres

PostgreSQL 15 (pgvector image) backing store for honcho on :5432, with a 16Gi
`data` volumeClaimTemplate on `longhorn-standard` and an init.sql ConfigMap
creating the vector and pg_trgm extensions, mounted into the entrypoint's
initdb dir. Credentials come from a SOPS basic-auth secret; the netpol admits
only honcho pods.

## Layout

- `base/` — StatefulSet, Service (:5432), init.sql ConfigMap, VPA, netpol.
- `overlays/nishir/` — namespace, basic-auth secret generator
  (disableNameSuffixHash).
- `overlays/nishir-tailnet/` — database labels.
