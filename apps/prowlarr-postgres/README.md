# prowlarr-postgres

CloudNativePG cluster for prowlarr, in the `shikanime-postgres` namespace: one
instance on a node-local `longhorn-scratch` volume, with continuous backups to
the `cnpg-backups` bucket. A `Database` resource adds `prowlarr-log` for the
event log.

Clients connect to `prowlarr-rw` over TLS, with the certificate cert-manager
issues into the `prowlarr-tls` Secret. Credentials come from the
`prowlarr-postgres-app` basic-auth Secret. Losing the disk or deleting the
`Cluster` loses the volume, so getting the data back then takes a restore from
the bucket.
