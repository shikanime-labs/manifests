# authelia

Authentication/authorization server and OIDC 1.0 identity provider for the
nishir platform, replacing dex. A three-replica Deployment running
`authelia/authelia` serving HTTPS :9091 with the cluster CA cert
(via the `tls` component) plus a Prometheus exporter on :9959. Configuration
is the SOPS-encrypted `configuration.enc.yaml`, emitted as
`configuration.yaml`, mounted read-only at
`/config`; state lives in Postgres (`apps/authelia-postgres`) and sessions in
Valkey (`apps/authelia-valkey`).

OIDC clients are migrated 1:1 from dex (forgejo, gitea-mirror, synapse,
hermes-agent, vaultwarden, immich, copyparty); client secrets are stored as
PBKDF2-SHA512 digests. The LDAP backend is lldap
(`lldap.shikanime-identity.svc.cluster.local:6360`).

Exposed at `accounts.i.shikanime.studio` and `accounts.taila659a.ts.net`
via the per-app BYOD Envoy gateway (same pattern as lldap/dex). NOTE: when
re-encrypting, the `encrypted_regex` collaterally matches `server.tls.key`
(a plaintext path) — Flux decrypts transparently, so this is harmless.

## Layout

- `base/` — Deployment, PodDisruptionBudget, Service (:9091, metrics :9959),
  HTTPRoutes, NetworkPolicy (forgejo), VPA.
- `components/monitoring/` — scrape, alerts, NetworkPolicy for vmagent.
- `components/postgres/` — points the Deployment at the CloudNativePG database
  over TLS, over the address in the configuration file.
- `components/tls/` — serving certificate on the Deployment and the Service
  port.
- `components/valkey/` — connects to Valkey over TLS with a client certificate,
  over the address in the configuration file.
- `overlays/nishir/` — Certificate, Gateway, BackendTLSPolicy, all four
  components.
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, tailnet hostname, and
  the `authelia` Secret from `authelia/configuration.enc.yaml`.
