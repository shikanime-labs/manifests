# Synapse

Matrix homeserver (matrixdotorg/synapse) for the shikanime office Matrix
deployment. Single-replica StatefulSet serving the client-server API on :8008
and /metrics on :9090 (scraped by a VMServiceScrape); the tls component adds the
federation port :8448 with a cert from the nishir ClusterIssuer. The
startup-config volume projects homeserver.yaml plus the mautrix-* registration
and doublepuppet files for all eight bridges, so synapse loads every bridge as
an appservice on boot. The tls and monitoring netpols admit the mautrix
bridges and hermes-agent on https and vmagent on metrics; the cluster
default policy at `clusters/nishir/base/netpol.yaml` admits
envoy-gateway-system on all ports.

An Envoy Gateway fronts the homeserver, published as `matrix` over Tailscale
(funnel). Routes `matrix.i.shikanime.studio` to synapse's https :8448
(`Host matrix.taila659a.ts.net`), plus the mautrix bridge-discovery well-known
listing the eight *.matrix.i.shikanime.studio bridge endpoints. The
`matrix-discord-media` hostname is routed straight to the discord bridge for
direct media downloads. TLS terminates on :443 from the
`studio-shikanime-i-matrix` Certificate.

## Layout

- `base/` — sts.yaml (1 replica, 64Gi `data` VCT on `longhorn-standard`),
  svc.yaml (http :8008, metrics :9090), vpa.yaml, httproute.yaml (matrix,
  matrix-discord-media, matrix-redirect).
- `components/mautrix/` — projects eight bridge registration and doublepuppet
  Secrets into Synapse, and adds `matrix-discord-media`, well-known discovery,
  and CORS route patches.
- `components/monitoring/` — VMServiceScrape on the metrics port, netpol
  admitting vmagent on metrics.
- `components/postgres/` — `PGPASSWORD` from `synapse-postgres-app` and
  Postgres TLS mounts from `synapse-postgres-tls`.
- `components/tls/` — https :8448 port, TLS secret mount, probes, netpol
  admitting hermes-agent and the eight mautrix bridges on https.
- `overlays/nishir/` — Certificate `synapse-tls` (nishir issuer), Gateway
  (synapse), BackendTLSPolicy for synapse's TLS backend, HTTPRouteFilter
  `matrix-mautrix-wellknown`, patch-sts.yaml projecting the startup-config
  volume, inline JSON6902 HTTPRoute hostname and parentRef patches.
- `overlays/nishir-tailnet/` — SOPS homeserver.yaml + log config
  secretGenerator; GatewayClass + EnvoyProxy (tailscale LB).
