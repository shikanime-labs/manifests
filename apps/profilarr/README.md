# profilarr

Profilarr (ghcr.io/dictionarry-hub/profilarr) keeps the quality profiles and
custom formats of radarr and sonarr in step with a rules database such as TRaSH
Guides. It can't manage lidarr or whisparr. Web UI on :6868 (svc `profilarr`)
behind a tailscale Envoy Gateway; its SQLite database and the cloned rules live
on the 1Gi `config` volume at `/config`.

The connections to radarr and sonarr, the databases and the sync settings are
made in the web UI, not here.

## Layout

- `base/` — StatefulSet (http :6868, `/api/v1/health` probes, own login off
  because the gateway signs people in), Service, HTTPRoutes, NetworkPolicy (no
  other pod), VPA.
- `components/oidc/` — sign-in with Authelia at the gateway (SecurityPolicy) and
  the open health route.
- `overlays/nishir/` — Certificate, Gateway, oidc component and its
  `profilarr-oidc-client` Secret.
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, tailnet hostname.
