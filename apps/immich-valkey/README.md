# immich-valkey

Valkey for Immich's job queues, in the `shikanime-valkey` namespace, managed by
the Hyperspike operator: one primary and one replica, with cluster mode off.
Immich connects to the `immich` Service, which always leads to the primary.

A planned stop, such as a node drain, hands over to the replica without losing
writes. When the primary is lost, the operator promotes the replica. Only the
operator does that, so there is no failover while it is down.

Hyperspike runs it because the Valkey project's own operator only supports
cluster mode, which Immich's queues can't use.
