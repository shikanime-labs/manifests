# Immich Postgres

CloudNativePG cluster for immich, in the `shikanime-postgres` namespace: two
instances on different nodes, each on its own `longhorn-scratch` volume, with
continuous backups to the `cnpg-backups` bucket. It runs the official minimal
image and mounts two extension images: pgvector from CloudNativePG and
VectorChord from TensorChord. The `Database` resource manages the extensions.
The `immich` role is a superuser because Immich expects one.

Two versions are held back: Postgres 18, because the backups built into Immich
3.4.3 refuse 19, and pgvector 0.8, because VectorChord 1.1 isn't known to work
with 1.0. The minimal image has no `en_US.utf8`, so the database sorts with
ICU's `en-US`.

Clients connect to `immich-rw` over TLS, with the certificate cert-manager
issues into the `immich-tls` Secret. Credentials come from the
`immich-postgres-app` basic-auth Secret. Deleting the `Cluster` deletes its
volume claims, so getting the data back then takes a restore from the bucket.
