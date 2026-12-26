# metatube

CloudNativePG cluster for metatube, in the `shikanime-postgres` namespace: two
instances on different nodes, each on its own single-replica Longhorn volume.
Metatube connects to `metatube-rw`. Credentials come from the
`metatube-postgres-env` basic-auth Secret. The operator owns the volume claims,
so Flux never prunes the `Cluster`.
