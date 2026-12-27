# synapse

Matrix homeserver (matrixdotorg/synapse) for the shikanime office Matrix
deployment. Single-replica StatefulSet serving the client-server API on :8008
and /metrics on :9090 (scraped by a VMServiceScrape); the tls component adds the
federation port :8448 with a cert from the nishir ClusterIssuer. The
startup-config volume projects homeserver.yaml plus the mautrix-* registration
and doublepuppet files for all eight bridges, so synapse loads every bridge as
an appservice on boot. NetworkPolicy admits only the mautrix bridges,
hermes-agent, and the Envoy data plane (envoy-gateway-system).

An Envoy Gateway fronts the homeserver, published as `matrix` over Tailscale
(funnel). Routes `matrix.i.shikanime.studio` to synapse's https :8448
(`Host matrix.taila659a.ts.net`), plus the mautrix bridge-discovery well-known
listing the eight *.matrix.i.shikanime.studio bridge endpoints. The
`matrix-discord-media` hostname is routed straight to the discord bridge for
direct media downloads. TLS terminates on :443 from the
`studio-shikanime-i-matrix` Certificate.

## Layout

- `base/` — StatefulSet (64Gi `data` volume), Service (http :8008, metrics
  :9090), HTTPRoutes, VPA.
- `components/mautrix/` — the registration files of the eight bridges and the
  route for Discord media.
- `components/monitoring/` — scrape, alerts, NetworkPolicy for vmagent.
- `components/postgres/` — the database in `synapse-postgres` over TLS, login
  from the `synapse-postgres-app` Secret.
- `components/tls/` — HTTPS :8448 port, certificate, probes, NetworkPolicy for
  the bridges and hermes-agent.
- `overlays/nishir/` — Certificate, Gateway, BackendTLSPolicy, HTTPRouteFilter
  for the static bridge list, all components.
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, tailnet hostname, and
  the `synapse` Secret with `homeserver.yaml` and the log settings.
