# mautrix-slack-postgres

CloudNativePG cluster for mautrix-slack, in the `shikanime-postgres` namespace:
two instances on different nodes, each on its own `longhorn-scratch` volume,
with continuous backups to the `cnpg-backups` bucket.

Clients connect to `mautrix-slack-rw` over TLS, with the certificate
cert-manager issues into the `mautrix-slack-tls` Secret. Credentials come from
the `mautrix-slack-postgres-app` basic-auth Secret. Deleting the `Cluster`
deletes its volume claims, so getting the data back then takes a restore from
the bucket.
