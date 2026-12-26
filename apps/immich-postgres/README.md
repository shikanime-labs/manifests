# immich-postgres

PostgreSQL backing the immich stack (ghcr.io/immich-app/postgres
16-vectorchord0.4.3-pgvectors0.2.0, port :5432) with the vectorchord and
pgvector extensions immich needs. Credentials come from the
`immich-postgres-env` basic-auth Secret with keys database, username, and
password; data sits on the 4Gi `data` volumeClaimTemplate on
`longhorn-standard`. Only the immich
pod may connect (NetworkPolicy).

## Layout

- `base/` — StatefulSet, Service, NetworkPolicy, VPA.
- `overlays/nishir/` — SOPS basic-auth Secret `immich-postgres-env`.
- `overlays/nishir-tailnet/` — `nishir-media` labels.
