# whisparr

Whisparr (ghcr.io/hotio/whisparr) manages the adult library: it queries prowlarr
for releases and hands them to qbittorrent. Web UI on :6969 (svc `whisparr`);
the TLS component re-exposes it on https :9898, admitted from prowlarr and
maintainerr by the NetworkPolicy.

## Layout

- `base/` — StatefulSet (http :6969, `/ping` probes, 8Gi `config` volume),
  Service, HTTPRoutes, NetworkPolicy (prowlarr, maintainerr), VPA.
- `components/oidc/` — sign-in with Authelia at the gateway (SecurityPolicy) and
  its callback route.
- `components/postgres/` — the databases in `whisparr-postgres` over TLS, login
  from the `whisparr-postgres-app` Secret.
- `components/tls/` — HTTPS :9898 with a pkcs12 keystore from Secret
  `whisparr-tls`.
- `overlays/nishir/` — Certificate, all components, settings in the
  `whisparr-env` Secret, mounts all of `sukebe-videos-data` once, at `/data`,
  because hardlinks fail across mounts. A remote path mapping turns
  qBittorrent's `/downloads/whisparr/` into `/data/downloads/`. The volume's
  folders are capitalised, with lowercase links beside them, so `/data/videos`
  is `Videos/`. `sukebe-scenes-data` is mounted at `/data/Videos/Import`, the
  real path, so files from there are copied.
- `overlays/nishir-tailnet/` — labels.
