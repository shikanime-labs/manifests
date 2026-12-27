# immich

Immich server (ghcr.io/immich-app/immich-server): self-hosted photo
manager on HTTP :2283, plus a :8081 metrics port scraped by vmagent. Uploads
live on the `data` volumeClaimTemplate (128Gi, `longhorn-capacity`)
beside a read-only `timeline-data` PVC. DB credentials come from files under
/run/secrets/immich-postgres (DB_USERNAME_FILE / DB_PASSWORD_FILE /
DB_DATABASE_NAME_FILE); it also reaches its
Valkey (`apps/immich-valkey`) on :6379 and immich-ml on :3003.
The NetworkPolicy admits vmagent on the metrics port.

## Layout

- `base/` — StatefulSet, Service, HTTPRoutes, VPA.
- `components/gpu/` — a claim on a whole Radeon 780M through AMD's DRA driver,
  for hardware transcoding.
- `components/machine-learning/` — the address of immich-ml.
- `components/monitoring/` — scrape and NetworkPolicy for vmagent.
- `components/postgres/`, `components/valkey/` — the database in
  `immich-postgres` and the queue in `immich-valkey`, both over TLS.
- `overlays/nishir/` — Certificate, Gateway, all components, `timeline-data`,
  account Secrets, and a pin to kirvesh, which holds the only replica of its
  volume.
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, tailnet hostname, and
  `immich-config` from `immich/config.enc.yaml` (external domain, VAAPI, SMTP,
  Authelia sign-in). Its name carries a hash, so a config edit rolls the server.
