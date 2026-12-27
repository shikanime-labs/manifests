# honcho-postgres

CloudNativePG cluster for honcho, in the `shikanime-postgres` namespace: two
instances on different nodes, each on its own `longhorn-scratch` volume, with
continuous backups to the `cnpg-backups` bucket. The official image includes
pgvector, and the `Database` resource manages the extensions.

Clients connect to `honcho-rw` over TLS, with the certificate cert-manager
issues into the `honcho-tls` Secret. Credentials come from the
`honcho-postgres-app` basic-auth Secret. Deleting the `Cluster` deletes its
volume claims, so getting the data back then takes a restore from the bucket.
