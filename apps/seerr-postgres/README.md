# seerr-postgres

CloudNativePG cluster for seerr, in the `shikanime-postgres` namespace: one
instance on a replicated `longhorn-standard` volume, with continuous backups to
the `cnpg-backups` bucket.

Clients connect to `seerr-rw` over TLS, with the certificate cert-manager issues
into the `seerr-tls` Secret. Credentials come from the `seerr-postgres-env`
basic-auth Secret. Deleting the `Cluster` deletes its volume claim, so getting
the data back then takes a restore from the bucket.
