# mautrix-whatsapp-postgres

CloudNativePG cluster for mautrix-whatsapp, in the `shikanime-postgres`
namespace: one instance on a node-local `longhorn-scratch` volume, with
continuous backups to the `cnpg-backups` bucket.

Clients connect to `mautrix-whatsapp-rw` over TLS, with the certificate
cert-manager issues into the `mautrix-whatsapp-tls` Secret. Credentials come
from the `mautrix-whatsapp-postgres-app` basic-auth Secret. Losing the disk or
deleting the `Cluster` loses the volume, so getting the data back then takes a
restore from the bucket.
