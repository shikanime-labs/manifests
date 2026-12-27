# Sonarr

Sonarr (lscr.io/linuxserver/sonarr 4.0.20) manages the TV show library: it
queries prowlarr for releases and hands them to qbittorrent. Web UI on :8989
(svc `sonarr`); the TLS component re-exposes it on https :9898, admitted from
prowlarr, bazarr, seerr, jellyfin and maintainerr by the NetworkPolicy.

## Layout

- `base/` — StatefulSet (http :8989, `/ping` probes), Service, two
  HTTPRoutes, the `config` volumeClaimTemplate, 4Gi `longhorn-standard`,
  NetworkPolicy (ingress from prowlarr, bazarr, seerr, jellyfin and
  maintainerr), VPA.
- `components/oidc/` — `sonarr-api` and `sonarr-health` HTTPRoutes, the OIDC
  SecurityPolicy, and client Secret name reference.
- `components/postgres/` — Postgres host, main and log databases, credentials
  from `sonarr-postgres-app`, and TLS from `sonarr-postgres-tls`.
- `components/tls/` — HTTPS :9898 with a pkcs12 keystore from Secret
  `sonarr-tls`.
- `overlays/nishir/` — Certificate (nishir ClusterIssuer), config.xml and
  pkcs12-password SOPS Secrets, mounts all of
  `shows-data` once, at `/data`, because hardlinks fail across mounts. A
  remote path mapping turns qBittorrent's `/downloads/sonarr/` into
  `/data/downloads/`. The volume's folders are
  capitalised, with lowercase links beside them, so `/data/shows` is `Shows/`.
- `overlays/nishir-tailnet/` — tailscale Ingress (host `sonarr`), netpol for
  `tailscale-system`, `nishir-media` labels.
