# sonarr

Sonarr (lscr.io/linuxserver/sonarr) manages the TV show library: it
queries prowlarr for releases and hands them to qbittorrent. Web UI on :8989
(svc `sonarr`); the TLS component re-exposes it on https :9898, admitted from
prowlarr, bazarr, seerr, jellyfin, maintainerr and profilarr by the
NetworkPolicy.

## Layout

- `base/` — StatefulSet (http :8989, `/ping` probes, 4Gi `config` volume),
  Service, HTTPRoutes, NetworkPolicy (prowlarr, bazarr, seerr, jellyfin,
  maintainerr, profilarr), VPA.
- `components/oidc/` — sign-in with Authelia at the gateway (SecurityPolicy) and
  its callback route.
- `components/postgres/` — the databases in `sonarr-postgres` over TLS, login
  from the `sonarr-postgres-app` Secret.
- `components/tls/` — HTTPS :9898 with a pkcs12 keystore from Secret
  `sonarr-tls`.
- `overlays/nishir/` — Certificate, Gateway, all components, settings in the
  `sonarr-env` Secret, mounts all of `shows-data` once, at `/data`, because
  hardlinks fail across mounts. A remote path mapping turns qBittorrent's
  `/downloads/sonarr/` into `/data/downloads/`. The volume's folders are
  capitalised, with lowercase links beside them, so `/data/shows` is `Shows/`.
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, tailnet hostname.
