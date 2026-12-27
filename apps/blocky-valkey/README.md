# blocky-valkey

Valkey cluster for blocky, in the `shikanime-valkey` namespace, managed by the
Valkey project's operator: one shard, no replica, no volume. Blocky connects to
`valkey-blocky` and starts and runs without it, so a restart only empties the
cache.

The operator only runs Valkey in cluster mode, where one command can't touch
keys in different slots. Blocky's cache flush does, so it clears Blocky's memory
but leaves the entries in Valkey until they expire.

It has no replica because Blocky can't use one: the operator's only address
covers every pod, Blocky connects like to a single server, and a replica answers
`MOVED` instead of serving it.
