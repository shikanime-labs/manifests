# seerr

Seerr (ghcr.io/seerr-team/seerr) is the request front-end for the media stack:
users request movies and shows that radarr and sonarr then fulfill, and jellyfin
can reach it for deep links. Web UI on :5055 (svc `seerr`) behind its own Envoy
Gateway; database in `seerr-postgres`, config on the 512Mi `config` volume.
Cached images sit in an `emptyDir` and are fetched again after the pod is
recreated.

## Layout

- `base/` — StatefulSet (http :5055, `/api/v1/status` probes), Service,
  HTTPRoutes, NetworkPolicy (jellyfin, maintainerr, `tailscale-system`), VPA.
- `components/config-sync/` — an rclone init container that copies the settings
  from the `seerr` Secret to the config volume at start.
- `components/postgres/` — the database in `seerr-postgres` over TLS, login from
  the `seerr-postgres-app` Secret.
- `overlays/nishir/` — Certificate, Gateway, both components, the `seerr` Secret
  from `seerr/config.enc.yaml`.
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, tailnet hostname.
