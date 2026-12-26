# mautrix-linkedin-postgres

CloudNativePG cluster for mautrix-linkedin, in the `shikanime-postgres`
namespace: one instance on a replicated `longhorn-standard` volume, with
continuous backups to the `cnpg-backups` bucket.

Clients connect to `mautrix-linkedin-rw` over TLS, with the certificate
cert-manager issues into the `mautrix-linkedin-tls` Secret. Credentials come
from the `mautrix-linkedin-postgres-env` basic-auth Secret. Deleting the
`Cluster` deletes its volume claim, so getting the data back then takes a
restore from the bucket.
