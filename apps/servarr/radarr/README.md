# Radarr

Radarr (lscr.io/linuxserver/radarr 7.0.3) manages the movie library: it queries
prowlarr for releases and hands them to qbittorrent. Web UI on :7878 (svc
`radarr`); the TLS component re-exposes it on https :9898, admitted from
prowlarr, bazarr, seerr, jellyfin and maintainerr by the NetworkPolicy.

## Layout

- `base/` — StatefulSet (http :7878, `/ping` probes), Service, two
  HTTPRoutes, the `config` volumeClaimTemplate, 2Gi `longhorn-standard`,
  NetworkPolicy (ingress from prowlarr, bazarr, seerr, jellyfin and
  maintainerr), VPA.
- `components/oidc/` — `radarr-api` and `radarr-health` HTTPRoutes, the OIDC
  SecurityPolicy, and client Secret name reference.
- `components/postgres/` — main and log database connection strings with
  credentials from `radarr-postgres-app` and TLS from `radarr-postgres-tls`.
- `components/tls/` — HTTPS :9898 with a pkcs12 keystore from Secret
  `radarr-tls`.
- `overlays/nishir/` — Certificate (nishir ClusterIssuer), config.xml and
  pkcs12-password SOPS Secrets, mounts all of
  `movies-data` once, at `/data`, because hardlinks fail across mounts. A
  remote path mapping turns qBittorrent's `/downloads/radarr/` into
  `/data/downloads/`. The volume's folders are
  capitalised, with lowercase links beside them, so `/data/movies` is `Movies/`.
- `overlays/nishir-tailnet/` — tailscale Ingress (host `radarr`), netpol for
  `tailscale-system`, `nishir-media` labels.
