# radarr

Radarr (lscr.io/linuxserver/radarr) manages the movie library: it queries
prowlarr for releases and hands them to qbittorrent. Web UI on :7878 (svc
`radarr`); the TLS component re-exposes it on https :9898, admitted from
prowlarr, bazarr, seerr, jellyfin, maintainerr and profilarr by the
NetworkPolicy.

## Layout

- `base/` — StatefulSet (http :7878, `/ping` probes, 2Gi `config` volume),
  Service, HTTPRoutes, NetworkPolicy (prowlarr, bazarr, seerr, jellyfin,
  maintainerr, profilarr), VPA.
- `components/oidc/` — sign-in with Authelia at the gateway (SecurityPolicy) and
  its callback route.
- `components/postgres/` — the databases in `radarr-postgres` over TLS, login
  from the `radarr-postgres-app` Secret.
- `components/tls/` — HTTPS :9898 with a pkcs12 keystore from Secret
  `radarr-tls`.
- `overlays/nishir/` — Certificate, Gateway, all components, settings in the
  `radarr-env` Secret, mounts all of `movies-data` once, at `/data`, because
  hardlinks fail across mounts. A remote path mapping turns qBittorrent's
  `/downloads/radarr/` into `/data/downloads/`. The volume's folders are
  capitalised, with lowercase links beside them, so `/data/movies` is `Movies/`.
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, tailnet hostname.
