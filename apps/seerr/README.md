# Seerr

Seerr (ghcr.io/seerr-team/seerr v3.5.2) is the request front-end for the media
stack: users request movies and shows that radarr and sonarr then fulfill, and
jellyfin can reach it for deep links. Web UI on :5055 (svc `seerr`) behind a
Gateway with a tailscale-class EnvoyProxy; database in `seerr-postgres`,
config on the `config` volumeClaimTemplate (512Mi).

## Layout

- `base/` — StatefulSet (http :5055, `/api/v1/status` probes), Service,
  volumeClaimTemplate `config`, NetworkPolicy (ingress from jellyfin,
  maintainerr and the tailscale-system namespace), VPA.
- `overlays/nishir/` — Secret `seerr` from SOPS `config.enc.yaml`, mounted by
  the config-sync init container.
- `overlays/nishir-tailnet/` — tailscale-class EnvoyProxy + GatewayClass,
  host `seerr-gateway.taila659a.ts.net`, `nishir-media` labels.
