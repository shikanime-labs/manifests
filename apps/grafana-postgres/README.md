# grafana-postgres

CloudNativePG cluster for grafana, in the `shikanime-postgres` namespace: two
instances on different nodes, each on its own `longhorn-scratch` volume. Grafana
connects to `grafana-rw` over TLS and checks its certificate, which cert-manager
issues into the `grafana-tls` Secret. Credentials come from the
`grafana-postgres-app` basic-auth Secret. Deleting the `Cluster` deletes its
volume claims, so getting the data back then takes a restore from the bucket.
