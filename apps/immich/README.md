# Immich

Immich server (ghcr.io/immich-app/immich-server v3.4.3): self-hosted photo
manager on HTTP :2283, plus a :8081 metrics port scraped by vmagent. Uploads
live on the `data` volumeClaimTemplate (128Gi, `longhorn-capacity` on nishir)
beside a read-only `timeline-data` PVC. DB credentials come from files under
/run/secrets/immich-postgres (DB_USERNAME_FILE / DB_PASSWORD_FILE /
DB_DATABASE_NAME_FILE); it also reaches immich-valkey :6379 and immich-ml :3003.
The NetworkPolicy admits only vmagent on metrics.

## Layout

- `base/` — StatefulSet, Service, HTTPRoute, VPA.
- `components/monitoring/` — VMServiceScrape on /metrics (60s).
- `overlays/nishir/` — `immich-env` Secret (.enc.env), read-only
  `timeline-data` volume, monitoring component, UM880 Radeon 780M node
  affinity with Intel iGPU fallback + `/dev/dri` mount for hardware transcoding
  (ffmpeg `accel: vaapi` in the server config).
- `overlays/nishir-tailnet/` — tailscale EnvoyProxy LB + GatewayClass, SOPS
  `config.yaml` (externalDomain immich.i.shikanime.studio, ffmpeg VAAPI, SMTP,
  Authelia OAuth) as a hash-suffixed `immich-config` Secret, so a config edit
  rolls the server.
