# Bazarr

Bazarr (lscr.io/linuxserver/bazarr 1.6.3) manages subtitles for the media stack:
it downloads subs for the movies and shows libraries and is reachable from
prowlarr for indexer lookups. Web UI on :6767 (svc `bazarr`) behind the
`bazarr` HTTPRoute on Gateway `bazarr` at `bazarr.i.shikanime.studio`; the
tailnet flavor rides a BYOD Envoy gateway with a tailscale-class LB at
`bazarr-gateway.taila659a.ts.net`. Database in `bazarr-postgres`, config on
the `config` volumeClaimTemplate, 512Mi `longhorn-standard`.

## Layout

- `base/` — StatefulSet (http :6767, TCP probes, PUID/PGID/TZ), Service,
  the `config` volumeClaimTemplate, NetworkPolicy (ingress from prowlarr only),
  VPA.
- `components/config-sync/` — rclone initContainer copies `config.yaml` from
  the `bazarr` Secret into the `config` volume.
- `components/postgres/` — Postgres host, credentials from
  `bazarr-postgres-app`, and TLS from `bazarr-postgres-tls`.
- `overlays/nishir/` — PVC pinned to `longhorn-standard`, mounts
  `Movies/` of `movies-data` and `Shows/` of `shows-data`, Secret `bazarr`
  (`config.enc.yaml`).
- `overlays/nishir-tailnet/` — tailscale Ingress (host `bazarr`), netpol opened
  to `tailscale-system`, `nishir-media` labels.
