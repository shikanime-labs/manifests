# authelia-valkey

Valkey 9 (valkey/valkey 9-alpine) on :6379 as authelia's session store
(session.redis), enabling multi-replica authelia later. Persistent: AOF
enabled (--appendonly yes) on a 512Mi local-path volume. Only the authelia
pod may connect (NetworkPolicy).

`components/tls/` replaces the plain port with a TLS port, :6380, which requires
a client certificate from the nishir CA. The probes use a Unix socket in
`/data`, because TCP probes fill the log with failed TLS handshakes.
