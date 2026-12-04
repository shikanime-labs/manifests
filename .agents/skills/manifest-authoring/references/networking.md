# Networking

Route, hostname, and NetworkPolicy placement in this repo. Read this
file when touching HTTPRoutes, tailnet hostnames, or netpols.

## Routes And The Tailnet Overlay

Ingress is an `HTTPRoute` in `apps/<app>/base/` whose `parentRefs` the
overlay patches. The tailnet overlay adds the per-hostname route and
the `GatewayClass`/`EnvoyProxy`/`Gateway` infrastructure lives in the
tailnet overlay tree, not in the app base. Observed pattern: an app base
carries `httproute.yaml`; the `nishir-tailnet` overlay patches
`parentRefs` and adds hostnames.

Tailnet overlays append hostnames with a JSON6902 `op: add` on
`/spec/hostnames/-` with a scalar `value:`. Never pass a list value
(that appends a nested list) and never use `op: replace` on
`/spec/hostnames` in tailnet overlays.

Cluster-local internal hosts are prefixed where needed (e.g. `grafana`).
Hostname split is strict: `overlays/<cluster>/` carries
`*.i.shikanime.studio` ONLY; `overlays/<cluster>-tailnet/` carries
`*.taila659a.ts.net` ONLY. Never duplicate a hostname across both.

## NetworkPolicy Placement

Base keeps only transport-agnostic rules — typically a default-deny
ingress unless an intra-app flow exists. Observed
(clusters/nishir/base/netpol.yaml): a default-deny that allows only the
`envoy-gateway-system` namespace.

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
