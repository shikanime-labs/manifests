# blocky-valkey

Valkey for blocky, in the `shikanime-valkey` namespace, managed by Hyperspike's
Valkey operator: a primary and a replica, without a volume. The operator
promotes the replica when the primary is lost, and the `blocky` service follows
the primary.

Blocky starts and runs without it, so losing both pods only empties the cache.
