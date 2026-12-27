# hakurei-postgres

CloudNativePG cluster for [hakurei](../hakurei), in the `hakurei` namespace of the
virtual cluster [hakurei-vcluster](../hakurei-vcluster), which also runs the
operator: two instances on different nodes, each on its own `longhorn-scratch`
volume.

CloudNativePG generates the password. The game server reads the whole connection
string from the `uri` key of the `hakurei-app` Secret.

Flux never deletes the `Cluster`, even when its manifest is removed. There are no
backups yet. Deleting the `Cluster` by hand removes its volume claims. Longhorn
keeps the volumes, but getting saved battles and characters back from them is
manual.
