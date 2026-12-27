# authelia-valkey

Valkey for Authelia's sessions, in the `shikanime-valkey` namespace, managed by
the Hyperspike operator: one primary and one replica, with cluster mode off.
Authelia connects to the `authelia` Service, which always leads to the primary.
It accepts only TLS, with a client certificate from the nishir CA.

A planned stop, such as a node drain, hands over to the replica without losing
sessions. When the primary is lost, the operator promotes the replica. Only the
operator does that, so there is no failover while it is down.

Hyperspike runs it because the Valkey project's own operator only supports
cluster mode, which Authelia's sign-in can't use.
