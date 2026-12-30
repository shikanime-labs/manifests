# immich-valkey

Valkey for Immich's job queues, in the `shikanime-media-valkey` namespace, managed by
the Hyperspike operator: one primary and one replica, with cluster mode off.
Immich connects to the `immich` Service, which always leads to the primary,
with the password in the `immich-valkey` Secret. `apps/immich` has its own
copy inside the `immich-valkey-url` Secret: change both together.

A planned stop, such as a node drain, hands over to the replica without losing
writes. When the primary is lost, the operator promotes the replica. Only the
operator does that, so there is no failover while it is down.

The data is on an `emptyDir` of at most 1Gi, with an append-only file. It
survives a container or node restart, and a pod that starts empty copies it from
the other one. When both pods are deleted at once, the queued jobs are lost.
