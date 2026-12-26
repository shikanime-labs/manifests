# synapse-postgres

CloudNativePG cluster for synapse, in the `shikanime-postgres` namespace: one
instance on a replicated `longhorn-standard` volume, with continuous backups to
the `cnpg-backups` bucket.

Clients connect to `synapse-rw` over TLS, with the certificate cert-manager
issues into the `synapse-tls` Secret. Credentials come from the
`synapse-postgres-env` basic-auth Secret. Deleting the `Cluster` deletes its
volume claim, so getting the data back then takes a restore from the bucket.
