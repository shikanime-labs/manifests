# maintainerr

Maintainerr (ghcr.io/maintainerr/maintainerr) is the collections manager for the
media stack: it watches radarr/sonarr libraries and deletes stale items when
their watch windows expire. Web UI on :6246 (svc `maintainerr`) behind a
tailscale Envoy Gateway; data on the 512Mi `config` volume at `/opt/data`.

## Layout

- `base/` — StatefulSet (http :6246, `/api/health/live` and `/api/health/ready`
  probes), Service, HTTPRoutes, NetworkPolicy (no other pod), VPA.
- `components/oidc/` — sign-in with Authelia at the gateway (SecurityPolicy) and
  its callback route.
- `overlays/nishir/` — Certificate, Gateway, oidc component and its
  `maintainerr-oidc-client` Secret.
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, tailnet hostname.
