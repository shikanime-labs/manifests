# Lldap

LDAP identity store for the platform: a two-replica Deployment serving LDAP on
:3890 with env from the SOPS-encrypted `lldap-env` Secret
(`lldap-env/.enc.env`).
Headless Service (no ClusterIP), data in Postgres (`apps/lldap-postgres`), and a
NetworkPolicy that admits only the ldap and http ports.

The web UI (port 17170, named `http`) is exposed at
`https://lldap.i.shikanime.studio` by the BYOD `lldap` Gateway in
`overlays/nishir/gateway.yaml`, with TLS from the
`studio-shikanime-i-lldap` cert-manager Certificate. The tailnet overlay
fronts it with a tailscale EnvoyProxy at `lldap-gateway.taila659a.ts.net`
and adds an LDAPS TCPRoute on a TCP 6360 listener.

## Layout

- `base/` — deploy.yaml (3890 ldap + 17170 http, Postgres connection),
  svc.yaml (headless, ldap + http), httproute.yaml, vpa.yaml.
- `components/postgres/` — Postgres credentials from `lldap-postgres-app`,
  a verify-full `LLLDAP_DATABASE_URL`, and TLS from `lldap-postgres-tls`.
- `components/tls/` — adds an ldaps port (6360) to the Service and
  NetworkPolicy, patches the Deployment with serving certs.
- `overlays/nishir/` — cluster CA cert, postgres and tls components,
  secretGenerator `lldap-env` from `lldap-env/.enc.env`.
- `overlays/nishir-tailnet/` — tailscale EnvoyProxy + GatewayClass, LDAPS
  TCPRoute on a TCP 6360 Gateway listener, redirect HTTPRoute, hostname
  `lldap-gateway.taila659a.ts.net`; inherits `../nishir`.
