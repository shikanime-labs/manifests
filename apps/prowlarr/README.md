# Prowlarr

Prowlarr (lscr.io/linuxserver/prowlarr 3.2.1) is the indexer aggregator for the
media stack: lidarr, radarr, sonarr and whisparr query it for releases. Serves
on :9696 (svc `prowlarr`); the TLS component re-exposes it on https :6969, which
the base NetworkPolicy admits from all four -arr apps.

## Layout

- `base/` — StatefulSet (http :9696, `/ping` probes) with a `config` 2Gi
  volumeClaimTemplate on longhorn-standard and an rclone `config-sync`
  initContainer, Service, HTTPRoutes `prowlarr`, `prowlarr-api`,
  `prowlarr-health` and `prowlarr-redirect`, NetworkPolicy (ingress from the
  -arr apps and `tailscale-system`), VPA.
- `components/tls/` — HTTPS :6969 with a pkcs12 keystore from Secret
  `prowlarr-tls`.
- `overlays/nishir/` — Certificate `prowlarr-tls` from the nishir ClusterIssuer
  with a pkcs12 keystore, plus Certificate `studio-shikanime-i-prowlarr` from
  the studio-shikanime ClusterIssuer, Gateway `prowlarr`, SecurityPolicy
  `prowlarr-oidc-client` for OIDC via Authelia, `namereference.yaml`,
  `patch-sts.yaml` mounting the `prowlarr` config.xml Secret as
  startup-config, and SOPS secrets `prowlarr-pkcs12-password`,
  `prowlarr-oidc-client` and `prowlarr`.
- `overlays/nishir-tailnet/` — tailscale EnvoyProxy LB behind the HTTPRoutes at
  `prowlarr-gateway.taila659a.ts.net`, `nishir-media` labels.
