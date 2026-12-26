# metatube-postgres

CloudNativePG cluster for metatube, in the `shikanime-postgres` namespace: two
instances on different nodes, each on its own single-replica Longhorn volume.
Metatube connects to `metatube-rw` over TLS and checks its certificate, which
cert-manager issues into the `metatube-tls` Secret. Credentials come from the
`metatube-postgres-env` basic-auth Secret. Deleting the `Cluster` deletes its
volume claims, so getting the data back then takes a restore from the bucket.
