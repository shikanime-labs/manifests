# honcho-postgres

CloudNativePG cluster for honcho, in the `shikanime-postgres` namespace: one
instance on a node-local `longhorn-scratch` volume, with continuous backups to
the `cnpg-backups` bucket. The official image includes pgvector, and the
`Database` resource manages the extensions.

Clients connect to `honcho-rw` over TLS, with the certificate cert-manager
issues into the `honcho-tls` Secret. Credentials come from the
`honcho-postgres-env` basic-auth Secret. Losing the disk or deleting the
`Cluster` loses the volume, so getting the data back then takes a restore from
the bucket.
