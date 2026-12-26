# immich-postgres

CloudNativePG cluster for immich, in the `shikanime-postgres` namespace: one
instance on a replicated `longhorn-standard` volume, with continuous backups to
the `cnpg-backups` bucket. The image adds VectorChord, and the `immich` role is
a superuser because Immich manages its own extensions.

Clients connect to `immich-rw` over TLS, with the certificate cert-manager
issues into the `immich-tls` Secret. Credentials come from the
`immich-postgres-env` basic-auth Secret. Deleting the `Cluster` deletes its
volume claim, so getting the data back then takes a restore from the bucket.
