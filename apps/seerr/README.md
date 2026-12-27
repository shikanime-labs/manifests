# Seerr

Seerr (ghcr.io/seerr-team/seerr v3.5.2) is the request front-end for the media
stack: users request movies and shows that radarr and sonarr then fulfill, and
jellyfin can reach it for deep links. Web UI on :5055 (svc `seerr`) behind a
tailscale Ingress; database in `seerr-postgres`, config on PVC `seerr-config`
(512Mi). Cached images sit in an `emptyDir` and are fetched again after the pod
is recreated.

## Layout

- `base/` — StatefulSet (http :5055, `/api/v1/status` probes), Service,
  volumeClaimTemplate `config`, NetworkPolicy (ingress from jellyfin,
  maintainerr and the tailscale-system namespace), VPA.
- `components/config-sync/` — rclone initContainer copies `settings.json` from
  the `seerr` Secret into the `config` volume.
- `components/postgres/` — Postgres connection settings with credentials from
  `seerr-postgres-app` and TLS from `seerr-postgres-tls`.
- `overlays/nishir/` — Secret `seerr` from SOPS `config.enc.yaml`, mounted by
  the config-sync init container.
- `overlays/nishir-tailnet/` — tailscale-class EnvoyProxy + GatewayClass,
  host `seerr-gateway.taila659a.ts.net`, `nishir-media` labels.
