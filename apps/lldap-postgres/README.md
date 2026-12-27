# lldap-postgres

CloudNativePG cluster for lldap, in the `shikanime-postgres` namespace: two
instances on different nodes, each on its own `longhorn-scratch` volume. Lldap
connects to `lldap-rw` over TLS and checks its certificate, which cert-manager
issues into the `lldap-tls` Secret. Credentials come from the
`lldap-postgres-app` basic-auth Secret. Deleting the `Cluster` deletes its
volume claims, so getting the data back then takes a restore from the bucket.
