# Authelia Valkey

Valkey 9 (valkey/valkey 9-alpine) on :6379 as authelia's session store
(session.redis), enabling multi-replica authelia later. Persistent: AOF
enabled (--appendonly yes) on a 512Mi local-path volume. Only the authelia
pod may connect (NetworkPolicy).

## Layout

- `base/` — sts.yaml, svc.yaml, netpol.yaml, vpa.yaml.
- `overlays/nishir/` — namespace and the `part-of: authelia` label; no
  patches, no secrets.
