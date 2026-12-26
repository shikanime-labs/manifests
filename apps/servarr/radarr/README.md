# Radarr

Radarr (lscr.io/linuxserver/radarr 7.0.3) manages the movie library: it queries
prowlarr for releases and hands them to qbittorrent. Web UI on :7878 (svc
`radarr`); the TLS component re-exposes it on https :9898, admitted from
prowlarr, bazarr, seerr, jellyfin and maintainerr by the NetworkPolicy.

## Layout

- `base/` — StatefulSet (http :7878, `/ping` probes), Service, four
  HTTPRoutes, the `config` volumeClaimTemplate, 2Gi `longhorn-standard`,
  NetworkPolicy (ingress from prowlarr, bazarr, seerr, jellyfin and
  maintainerr), VPA.
- `components/tls/` — HTTPS :9898 with a pkcs12 keystore from Secret
  `radarr-tls`.
- `overlays/nishir/` — Certificates `radarr-tls` and
  `studio-shikanime-i-radarr` from the nishir and studio-shikanime
  ClusterIssuers, Gateway `radarr`, SecurityPolicy `radarr-oidc-client` for
  OIDC via Authelia, `namereference.yaml`, `patch-sts.yaml` mounting
  `movies-data` and `downloads-radarr-data`, and SOPS Secrets `radarr-env`,
  `radarr-pkcs12-password` and `radarr-oidc-client`.
- `overlays/nishir-tailnet/` — EnvoyProxy + GatewayClass `radarr`, tailscale
  host `radarr-gateway.taila659a.ts.net`, `nishir-media` labels.
