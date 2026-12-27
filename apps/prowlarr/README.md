# Prowlarr

Prowlarr (lscr.io/linuxserver/prowlarr 3.2.1) is the indexer aggregator for the
media stack: lidarr, radarr, sonarr and whisparr query it for releases. Serves
on :9696 (svc `prowlarr`); the TLS component re-exposes it on https :6969, which
the base NetworkPolicy admits from all four -arr apps.

## Layout

- `base/` — StatefulSet (http :9696, `/ping` probes) with a `config` 2Gi
  volumeClaimTemplate on longhorn-standard, Service, HTTPRoutes `prowlarr` and
  `prowlarr-redirect`, NetworkPolicy (ingress from the -arr apps and
  `tailscale-system`), VPA.
- `components/config-sync/` — rclone initContainer copies `config.xml` from
  the `prowlarr` Secret into the `config` volume.
- `components/oidc/` — API-key and health HTTPRoutes plus the OIDC
  SecurityPolicy and client Secret name reference.
- `components/postgres/` — main and log database connection strings with
  credentials from `prowlarr-postgres-app` and TLS from
  `prowlarr-postgres-tls`.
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
