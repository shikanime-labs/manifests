# Immich

Immich server (ghcr.io/immich-app/immich-server v3.4.3): self-hosted photo
manager on HTTP :2283, plus a :8081 metrics port scraped by vmagent. Uploads
live on the `data` volumeClaimTemplate (128Gi, `longhorn-capacity` on nishir)
beside a read-only `timeline-data` PVC. DB credentials come from files under
/run/secrets/immich-postgres (DB_USERNAME_FILE / DB_PASSWORD_FILE /
DB_DATABASE_NAME_FILE); it also reaches its
Valkey (`apps/immich-valkey`) on :6379 and immich-ml on :3003.
The NetworkPolicy admits only tailscale-system on http and vmagent on metrics.

## Layout

- `base/` — StatefulSet, Service, HTTPRoute, VPA.
- `components/gpu/` — a claim on a whole AMD GPU through AMD's DRA driver.
- `components/machine-learning/` — `IMMICH_MACHINE_LEARNING_URL` to
  `http://immich-ml:3003`.
- `components/monitoring/` — VMServiceScrape on /metrics (60s).
- `components/postgres/` — Postgres credentials, DSN, `vectorchord`, and TLS
  mount from `immich-postgres-tls`.
- `components/valkey/` — `REDIS_URL` from the `immich-valkey-url` Secret.
- `overlays/nishir/` — `immich` Secret (.enc.env), PVC swap to `immich-data` +
  `timeline-data`, monitoring component, a claim on a whole Radeon 780M through
  AMD's DRA driver for hardware transcoding (ffmpeg `accel: vaapi` in the server
  config), pinned to kirvesh, which holds the only replica of its volume.
- `overlays/nishir-tailnet/` — Tailscale Ingress, SOPS `config.yaml`
  (externalDomain immich.i.shikanime.studio, ffmpeg VAAPI, SMTP, Authelia
  OAuth) as a hash-suffixed `immich-config` Secret, so a config edit rolls the
  server.
