# seerr-postgres

CloudNativePG cluster for seerr, in the `shikanime-postgres` namespace: one
instance on a node-local `longhorn-scratch` volume, with continuous backups to
the `cnpg-backups` bucket.

Clients connect to `seerr-rw` over TLS, with the certificate cert-manager issues
into the `seerr-tls` Secret. Credentials come from the `seerr-postgres-env`
basic-auth Secret. Losing the disk or deleting the `Cluster` loses the volume,
so getting the data back then takes a restore from the bucket.
