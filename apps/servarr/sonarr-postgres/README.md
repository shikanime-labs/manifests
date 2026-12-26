# sonarr-postgres

CloudNativePG cluster for sonarr, in the `shikanime-postgres` namespace: one
instance on a replicated `longhorn-standard` volume, with continuous backups to
the `cnpg-backups` bucket. A `Database` resource adds `sonarr-log` for the event
log.

Clients connect to `sonarr-rw` over TLS, with the certificate cert-manager
issues into the `sonarr-tls` Secret. Credentials come from the
`sonarr-postgres-env` basic-auth Secret. Deleting the `Cluster` deletes its
volume claim, so getting the data back then takes a restore from the bucket.
