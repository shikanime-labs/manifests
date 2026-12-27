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
- `overlays/nishir/` — Certificate, Gateway, all components, settings in the
  `whisparr-env` Secret, mounts `sukebe-videos-data` (`/data/videos` with
  `sukebe-scenes-data` at `/data/videos/Import`) and `downloads-whisparr-data`.
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, tailnet hostname.
