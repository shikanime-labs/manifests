# Whisparr

Whisparr (ghcr.io/hotio/whisparr v3-3.1.0.2040) manages the adult library: it
queries prowlarr for releases and hands them to qbittorrent. Web UI on :6969
(svc `whisparr`); the TLS component re-exposes it on https :9898, admitted from
prowlarr and maintainerr by the NetworkPolicy.

## Layout

- `base/` — StatefulSet (http :6969, `/ping` probes), Service, two
  HTTPRoutes, the `config` volumeClaimTemplate, 8Gi `longhorn-standard`,
  NetworkPolicy (ingress from prowlarr and maintainerr), VPA.
- `components/oidc/` — `whisparr-api` and `whisparr-health` HTTPRoutes, the OIDC
  SecurityPolicy, and client Secret name reference.
- `components/postgres/` — Postgres host, main and log databases, credentials
  from `whisparr-postgres-app`, and TLS from `whisparr-postgres-tls`.
- `components/tls/` — HTTPS :9898 with a pkcs12 keystore from Secret
  `whisparr-tls`.
- `overlays/nishir/` — Certificates `whisparr-tls` and
  `studio-shikanime-i-whisparr` from the nishir and studio-shikanime
  ClusterIssuers, Gateway `whisparr`, SecurityPolicy `whisparr-oidc-client`
  for OIDC via Authelia, `namereference.yaml`, `patch-sts.yaml` mounting
  `sukebe-videos-data` (`/data/videos` with `sukebe-scenes-data` at
  `/data/videos/Import`) and `downloads-whisparr-data`, and SOPS Secrets
  `whisparr-env`, `whisparr-pkcs12-password` and `whisparr-oidc-client`.
- `overlays/nishir-tailnet/` — EnvoyProxy + GatewayClass `whisparr`, tailscale
  host `whisparr-gateway.taila659a.ts.net`, `nishir-media` labels.
