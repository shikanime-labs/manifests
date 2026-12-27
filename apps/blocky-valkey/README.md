# blocky-valkey

Valkey for Blocky's shared cache, in the `shikanime-valkey` namespace, managed by
the Hyperspike operator: one primary and one replica, with cluster mode off and
no volume. Blocky connects to the `blocky` Service, which always leads to the
primary, with the password in the `blocky-valkey-app` Secret.

Blocky starts and runs without it, so losing both pods only empties the cache.
