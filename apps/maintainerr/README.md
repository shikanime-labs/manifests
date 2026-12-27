# Maintainerr

Maintainerr (ghcr.io/maintainerr/maintainerr v3.34.0) is the collections
manager for the media stack: it watches radarr/sonarr libraries and
deletes stale items when their watch windows expire. Web UI on :6246
(svc `maintainerr`) behind a tailscale Envoy Gateway; data on the 512Mi
`config` VCT at `/opt/data`.

## Layout

- `base/` — StatefulSet (http :6246, `/api/health/live` + `/api/health/ready`
  probes), Service, HTTPRoute, NetworkPolicy (deny-all ingress; the gateway
  plane is cross-namespace), VPA.
- `components/oidc/` — `maintainerr-oidc-client` SecurityPolicy, API and
  health HTTPRoutes, and client Secret name reference.
- `overlays/nishir/` — cluster-CA cert, Gateway, SecurityPolicy OIDC fed by
  the `maintainerr-oidc-client` secret.
- `overlays/nishir-tailnet/` — tailscale BYOD EnvoyProxy (LB svc
  `maintainerr`), route hostnames, `nishir-media` labels.

The studio hostname `maintainerr.i.shikanime.studio` cert is issued by
the `studio-shikanime-i-maintainerr` Certificate in
`overlays/nishir/cert.yaml`, issued by ClusterIssuer `studio-shikanime`.
