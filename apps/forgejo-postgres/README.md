# forgejo-postgres

CloudNativePG cluster for forgejo, in the `shikanime-postgres` namespace: one
instance on a node-local `longhorn-scratch` volume, with continuous backups to
the `cnpg-backups` bucket.

Clients connect to `forgejo-rw` over TLS, with the certificate cert-manager
issues into the `forgejo-tls` Secret. Credentials come from the
`forgejo-postgres-app` basic-auth Secret. Losing the disk or deleting the
`Cluster` loses the volume, so getting the data back then takes a restore from
the bucket.
