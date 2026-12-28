# hakurei-postgres

CloudNativePG cluster for [hakurei](../hakurei), in the `hakurei` namespace of the
virtual cluster [hakurei-vcluster](../hakurei-vcluster), which also runs the
operator: two instances on different nodes. While both run, a commit waits until
the second one has it too, so losing one machine loses nothing.

CloudNativePG generates the password. The game server reads the whole connection
string from the `uri` key of the `hakurei-app` Secret.

Flux never deletes the `Cluster` or the virtual cluster, even when their manifests
are removed. Deleting either by hand removes the volume claims, but Longhorn keeps
the volumes.

## Backups

The instances use `longhorn-standard`, so Longhorn takes a snapshot of each volume
every hour and sends one to its backup bucket every day, kept for a week. If both
instances are lost for good, up to a day of play is lost. Restoring is manual:
restore the volume in Longhorn and import its data into a new `Cluster`. It has
not been rehearsed.

The other databases archive to the `cnpg-backups` bucket instead, which allows
restoring to any moment. That needs the bucket's keys inside the virtual cluster.
