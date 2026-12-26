# vaultwarden-postgres

CloudNativePG cluster for vaultwarden, in the `shikanime-postgres` namespace:
two instances on different nodes, each on its own `longhorn-scratch` volume.
Vaultwarden connects to `vaultwarden-rw` over TLS and checks its certificate,
which cert-manager issues into the `vaultwarden-tls` Secret. Credentials come
from the `vaultwarden-postgres-env` basic-auth Secret. Deleting the `Cluster`
deletes its volume claims, so getting the data back then takes a restore from
the bucket.
