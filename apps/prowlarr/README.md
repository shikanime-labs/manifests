# prowlarr

Prowlarr (lscr.io/linuxserver/prowlarr) is the indexer aggregator for the
media stack: lidarr, radarr, sonarr and whisparr query it for releases. Serves
on :9696 (svc `prowlarr`); the TLS component re-exposes it on https :6969, which
the base NetworkPolicy admits from all four -arr apps.

## Layout

- `base/` — StatefulSet (http :9696, `/ping` probes, 2Gi `config` volume),
  Service, HTTPRoutes, NetworkPolicy (the -arr apps, `tailscale-system`), VPA.
- `components/config-sync/` — an rclone init container that copies the settings
  from the `prowlarr` Secret to the config volume at start.
- `components/oidc/` — sign-in with Authelia at the gateway (SecurityPolicy) and
  its callback route.
- `components/postgres/` — the database in `prowlarr-postgres` over TLS, login
  from the `prowlarr-postgres-app` Secret.
- `components/tls/` — HTTPS :6969 with a pkcs12 keystore from Secret
  `prowlarr-tls`.
- `overlays/nishir/` — Certificate (pkcs12 keystore), Gateway, all components,
  their Secrets.
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, tailnet hostname.
