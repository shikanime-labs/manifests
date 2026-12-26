# radarr-postgres

CloudNativePG cluster for radarr, in the `shikanime-postgres` namespace: one
instance on a node-local `longhorn-scratch` volume, with continuous backups to
the `cnpg-backups` bucket. A `Database` resource adds `radarr-log` for the event
log.

Clients connect to `radarr-rw` over TLS, with the certificate cert-manager
issues into the `radarr-tls` Secret. Credentials come from the
`radarr-postgres-env` basic-auth Secret. Losing the disk or deleting the
`Cluster` loses the volume, so getting the data back then takes a restore from
the bucket.
