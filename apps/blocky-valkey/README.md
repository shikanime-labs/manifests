# blocky-valkey

Valkey 9 (valkey/valkey 9-alpine) on :6379 as blocky's redis cache
(redis.address blocky-valkey.shikanime.svc.cluster.local:6379). Blocky
starts and runs without it. The cache lives in an emptyDir, so the pod can run
on any node and starts empty. Only the blocky pod may connect (NetworkPolicy).

## Layout

- `base/` — Deployment, Service, NetworkPolicy, VPA.
- `overlays/nishir/` — base as-is, no patches.
- `overlays/nishir-tailnet/` — `nishir-platform` labels.
