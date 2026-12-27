# bazarr

Bazarr (lscr.io/linuxserver/bazarr) manages subtitles for the media stack: it
downloads subs for the movies and shows libraries and is reachable from prowlarr
for indexer lookups. Web UI on :6767 (svc `bazarr`) behind its own Envoy
Gateway; database in `bazarr-postgres`, config on the 512Mi `config` volume.

## Layout

- `base/` — StatefulSet (http :6767, TCP probes), Service, HTTPRoutes,
  NetworkPolicy (prowlarr only), VPA.
- `components/config-sync/` — an rclone init container that copies the settings
  from the `bazarr` Secret to the config volume at start.
- `components/postgres/` — the database in `bazarr-postgres` over TLS, login
  from the `bazarr-postgres-app` Secret.
- `overlays/nishir/` — Certificate, Gateway, `Movies/` of `movies-data` and
  `Shows/` of `shows-data`, the `bazarr` Secret from `bazarr/config.enc.yaml`.
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, tailnet hostname.
