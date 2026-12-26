# mautrix-googlechat-postgres

CloudNativePG cluster for mautrix-googlechat, in the `shikanime-postgres`
namespace: one instance on a single-copy `longhorn-local` volume, with
continuous backups to the `cnpg-backups` bucket.

Clients connect to `mautrix-googlechat-rw` over TLS, with the certificate
cert-manager issues into the `mautrix-googlechat-tls` Secret. Credentials come
from the `mautrix-googlechat-postgres-env` basic-auth Secret. Losing the disk or
deleting the `Cluster` loses the volume, so getting the data back then takes a
restore from the bucket.
