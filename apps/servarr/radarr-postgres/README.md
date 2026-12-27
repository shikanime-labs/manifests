# radarr-postgres

CloudNativePG cluster for radarr, in the `shikanime-postgres` namespace: two
instances on different nodes, each on its own `longhorn-scratch` volume, with
continuous backups to the `cnpg-backups` bucket. A `Database` resource adds
`radarr-log` for the event log.

Clients connect to `radarr-rw` over TLS, with the certificate cert-manager
issues into the `radarr-tls` Secret. Credentials come from the
`radarr-postgres-app` basic-auth Secret. Deleting the `Cluster` deletes its
volume claims, so getting the data back then takes a restore from the bucket.
