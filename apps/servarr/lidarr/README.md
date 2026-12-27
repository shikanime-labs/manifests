# Lidarr

Lidarr (lscr.io/linuxserver/lidarr 3.1.0) manages the music library: it
queries prowlarr for releases and hands them to qbittorrent. Web UI on :8686
(svc `lidarr`); the TLS component re-exposes it on https :6868, which the
NetworkPolicy admits from prowlarr.

## Layout

- `base/` — StatefulSet (http :8686, `/ping` probes), Service, two
  HTTPRoutes, the `config` volumeClaimTemplate, 2Gi `longhorn-standard`,
  NetworkPolicy (ingress from prowlarr), VPA.
- `components/oidc/` — `lidarr-api` and `lidarr-health` HTTPRoutes, the OIDC
  SecurityPolicy, and client Secret name reference.
- `components/tls/` — HTTPS :6868 with a pkcs12 keystore from Secret
  `lidarr-tls`.
- `overlays/nishir/` — Certificate (nishir ClusterIssuer), config.xml and
  pkcs12-password SOPS Secrets, mounts all of
  `music-data` once, at `/data`, because hardlinks fail across mounts. A
  remote path mapping turns qBittorrent's `/downloads/lidarr/` into
  `/data/downloads/`. The volume's folders are
  capitalised, with lowercase links beside them, so `/data/music` is `Music/`.
- `overlays/nishir-tailnet/` — tailscale Ingress (host `lidarr`), netpol for
  `tailscale-system`, `nishir-media` labels.
