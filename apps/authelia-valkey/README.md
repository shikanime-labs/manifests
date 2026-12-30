# authelia-valkey

Valkey for Authelia's sessions, in the `shikanime-identity-valkey` namespace, managed by
the Hyperspike operator: one primary and one replica, with cluster mode off.
Authelia connects to the `authelia` Service, which always leads to the primary.
It accepts only TLS, with a client certificate from the nishir CA, and requires
the password in the `authelia-valkey` Secret.

A planned stop, such as a node drain, hands over to the replica without losing
sessions. When the primary is lost, the operator promotes the replica. Only the
operator does that, so there is no failover while it is down.

The data is on an `emptyDir` of at most 1Gi, with an append-only file. It
survives a container or node restart, and a pod that starts empty copies it from
the other one. When both pods are deleted at once, everyone signs in again.
