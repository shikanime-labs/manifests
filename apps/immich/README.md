# immich

Immich server (ghcr.io/immich-app/immich-server v1.144.1): self-hosted photo
manager on HTTP :2283, plus a :8081 metrics port scraped by vmagent. Uploads
live on the `data` volumeClaimTemplate (64Gi, `longhorn-capacity` on nishir)
beside a read-only `timeline-data` PVC. DB credentials come from files under
/run/secrets/immich-postgres (DB_USERNAME_FILE / DB_PASSWORD_FILE /
DB_DATABASE_NAME_FILE); it also reaches immich-valkey :6379 and immich-ml :3003.
The NetworkPolicy admits only tailscale-system on http and vmagent on metrics.

## Layout

- `base/` — StatefulSet, Service, NetworkPolicy, VPA.
- `components/monitoring/` — VMServiceScrape on /metrics (60s).
- `overlays/nishir/` — `immich` Secret (.enc.env), PVC swap to `immich-data` +
  `timeline-data`, monitoring component, the `gpu-kirvesh` claim (AMD's DRA
  driver, shared with llama.cpp) for hardware transcoding (ffmpeg
  `accel: vaapi` in the server config), pinned to kirvesh, which holds the only
  replica of its volume.
- `overlays/nishir-tailnet/` — Tailscale Ingress, SOPS `config.yaml`
  (externalDomain immich.i.shikanime.studio, ffmpeg VAAPI, SMTP, Authelia
  OAuth) as a hash-suffixed `immich-config` Secret, so a config edit rolls the
  server.
