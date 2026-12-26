# Sonarr

Sonarr (lscr.io/linuxserver/sonarr 4.0.20) manages the TV show library: it
queries prowlarr for releases and hands them to qbittorrent. Web UI on :8989
(svc `sonarr`); the TLS component re-exposes it on https :9898, admitted from
prowlarr, bazarr, seerr, jellyfin and maintainerr by the NetworkPolicy.

## Layout

- `base/` — StatefulSet (http :8989, `/ping` probes), Service, four
  HTTPRoutes, the `config` volumeClaimTemplate, 4Gi `longhorn-standard`,
  NetworkPolicy (ingress from prowlarr, bazarr, seerr, jellyfin and
  maintainerr), VPA.
- `components/tls/` — HTTPS :9898 with a pkcs12 keystore from Secret
  `sonarr-tls`.
- `overlays/nishir/` — Certificates `sonarr-tls` and
  `studio-shikanime-i-sonarr` from the nishir and studio-shikanime
  ClusterIssuers, Gateway `sonarr`, SecurityPolicy `sonarr-oidc-client` for
  OIDC via Authelia, `namereference.yaml`, `patch-sts.yaml` mounting
  `shows-data` and `downloads-sonarr-data`, and SOPS Secrets `sonarr-env`,
  `sonarr-pkcs12-password` and `sonarr-oidc-client`.
- `overlays/nishir-tailnet/` — EnvoyProxy + GatewayClass `sonarr`, tailscale
  host `sonarr-gateway.taila659a.ts.net`, `nishir-media` labels.
