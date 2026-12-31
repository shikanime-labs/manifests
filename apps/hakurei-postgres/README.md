# hakurei-postgres

CloudNativePG cluster for [hakurei](../hakurei), in the game's own `hakurei`
namespace: two instances on different nodes, each on its own `longhorn-scratch`
volume, with continuous backups to the `cnpg-backups` bucket.

Unlike the other databases, this one shares a namespace with its app.
CloudNativePG therefore generates the password, and the game reads the whole
connection string from the `uri` key of the `hakurei-app` Secret.

An `ObjectStore` counts only in its own namespace, so the overlay has a second
one, from `configs/cnpg/base`, with a copy of its `cnpg-backups` Secret. Change
both copies together.

Flux never deletes the `Cluster`, even when its manifest is removed. Deleting it
by hand deletes its volume claims, so getting the data back then takes a restore
from the bucket.

## Layout

- `base/` — Cluster, ScheduledBackup, NetworkPolicy.
- `components/monitoring/` — scrape, NetworkPolicy for vmagent. The alerts are in
  `configs/cnpg`.
- `overlays/nishir/` — the `ObjectStore` and its Secret.
