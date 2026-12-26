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
  httproute.yaml, the `config` volumeClaimTemplate, 512Mi `longhorn-standard`,
  NetworkPolicy (ingress from prowlarr only), VPA; an rclone init container
  seeds `config.yaml` from the `bazarr` Secret.
- `overlays/nishir/` — mounts `movies-data` and `shows-data`, Secret `bazarr`
  (`config.enc.yaml`).
- `overlays/nishir-tailnet/` — EnvoyProxy + GatewayClass `bazarr`, tailscale
  host `bazarr-gateway.taila659a.ts.net`, `nishir-media` labels.
