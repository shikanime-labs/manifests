# lidarr

Lidarr (lscr.io/linuxserver/lidarr) manages the music library: it queries
prowlarr for releases and hands them to qbittorrent. Web UI on :8686 (svc
`lidarr`); the TLS component re-exposes it on https :6868, which the
NetworkPolicy admits from prowlarr.

## Layout

- `base/` — StatefulSet (http :8686, `/ping` probes, 2Gi `config` volume),
  Service, HTTPRoutes, NetworkPolicy (prowlarr), VPA.
- `components/oidc/` — sign-in with Authelia at the gateway (SecurityPolicy) and
  its callback route.
- `components/tls/` — HTTPS :6868 with a pkcs12 keystore from Secret
  `lidarr-tls`.
- `overlays/nishir/` — Certificate, Gateway, all components, settings in the
  `lidarr-env` Secret, mounts all of `music-data` once, at `/data`, because
  hardlinks fail across mounts. A remote path mapping turns qBittorrent's
  `/downloads/lidarr/` into `/data/downloads/`. The volume's folders are
  capitalised, with lowercase links beside them, so `/data/music` is `Music/`.
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, tailnet hostname.
