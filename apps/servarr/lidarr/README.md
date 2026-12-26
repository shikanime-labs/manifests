# lidarr

Lidarr (lscr.io/linuxserver/lidarr 8.1.2135) manages the music library: it
queries prowlarr for releases and hands them to qbittorrent. Web UI on :8686
(svc `lidarr`); the TLS component re-exposes it on https :6868, which the
NetworkPolicy admits from prowlarr.

## Layout

- `base/` — StatefulSet (http :8686, `/ping` probes), Service, four
  HTTPRoutes, the `config` volumeClaimTemplate, 2Gi `longhorn-standard`,
  NetworkPolicy (ingress from prowlarr), VPA.
- `components/tls/` — HTTPS :6868 with a pkcs12 keystore from Secret
  `lidarr-tls`.
- `overlays/nishir/` — Certificates `lidarr-tls` and
  `studio-shikanime-i-lidarr` from the nishir and studio-shikanime
  ClusterIssuers, Gateway `lidarr`, SecurityPolicy `lidarr-oidc-client` for
  OIDC via Authelia, `namereference.yaml`, `patch-sts.yaml` mounting
  `music-data` and `downloads-lidarr-data`, and SOPS Secrets `lidarr-env`,
  `lidarr-pkcs12-password` and `lidarr-oidc-client`.
- `overlays/nishir-tailnet/` — EnvoyProxy + GatewayClass `lidarr`, tailscale
  host `lidarr-gateway.taila659a.ts.net`, `nishir-media` labels.
