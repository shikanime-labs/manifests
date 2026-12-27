# Mautrix Googlechat Postgres

CloudNativePG cluster for mautrix-googlechat, in the `shikanime-postgres`
namespace: two instances on different nodes, each on its own `longhorn-scratch`
volume, with continuous backups to the `cnpg-backups` bucket.

Clients connect to `mautrix-googlechat-rw` over TLS, with the certificate
cert-manager issues into the `mautrix-googlechat-tls` Secret. Credentials come
from the `mautrix-googlechat-postgres-app` basic-auth Secret. Deleting the
`Cluster` deletes its volume claims, so getting the data back then takes a
restore from the bucket.
