# bazarr-postgres

CloudNativePG cluster for bazarr, in the `shikanime-postgres` namespace: one
instance on a replicated `longhorn-standard` volume, with continuous backups to
the `cnpg-backups` bucket.

Clients connect to `bazarr-rw` over TLS, with the certificate cert-manager
issues into the `bazarr-tls` Secret. Credentials come from the
`bazarr-postgres-env` basic-auth Secret. Deleting the `Cluster` deletes its
volume claim, so getting the data back then takes a restore from the bucket.
