# Networking

Route, hostname, and NetworkPolicy placement in this repo. Read this
file when touching HTTPRoutes, tailnet hostnames, or netpols.

## Routes And The Tailnet Overlay

Ingress is an `HTTPRoute` in `apps/<app>/base/`, without hostname or
parent. The `nishir` overlay adds both. Most web apps attach to the shared
`nishir` gateway and need nothing more. Which gateway to use, sign-in,
timeouts and rules between namespaces: `exposure-authoring`.

An app with its own gateway can also have a tailnet hostname. Tailnet
overlays append hostnames with a JSON6902 `op: add` on
`/spec/hostnames/-` with a scalar `value:`. Never pass a list value
(that appends a nested list) and never use `op: replace` on
`/spec/hostnames` in tailnet overlays.

Cluster-local internal hosts are prefixed where needed (e.g. `grafana`).
Hostname split is strict: `overlays/<cluster>/` carries
`*.i.shikanime.studio` ONLY; `overlays/<cluster>-tailnet/` carries
`*.taila659a.ts.net` ONLY. Never duplicate a hostname across both.

## NetworkPolicy Placement

Base keeps only transport-agnostic rules — typically a default-deny
ingress unless an intra-app flow exists. Each `shikanime-*` namespace
already refuses everything except the gateways, in
`configs/default/overlays/nishir/netpol.yaml`:

```yaml
spec:
  ingress:
    - from:
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: envoy-gateway-system
  podSelector: {}
  policyTypes:
    - Ingress
```

Exposure rules (envoy ingress, vmagent scrapes) are appended by inline
JSON6902 `patches:` entries in the overlay that owns the exposure path.
Netpol is enforced cross-app, but envoy data-plane pods reach app pods
even without a netpol ingress entry.
