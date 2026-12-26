# lldap

LDAP identity store for the platform: a two-replica Deployment serving LDAP on
:3890 with env from the SOPS-encrypted `lldap` Secret (`lldap/.enc.env`).
Headless Service (no ClusterIP), data in Postgres (`apps/lldap-postgres`), and a
NetworkPolicy that admits only the ldap and http ports.

The web UI (port 17170, named `http`) is exposed over the tailnet at
`https://lldap.i.shikanime.studio` via a BYOD Envoy Gateway (GatewayClass +
EnvoyProxy + Gateway + redirect route in `gateway.yaml` in the tailnet
overlay), with TLS from the `studio-shikanime-i-lldap` cert-manager
Certificate.

## Layout

- `base/` — deploy.yaml (3890 ldap + 17170 http, Postgres connection),
  svc.yaml (headless, ldap + http), httproute.yaml, netpol.yaml, vpa.yaml.
- `components/tls/` — adds an ldaps port (6360) to the Service and
  NetworkPolicy, patches the Deployment with serving certs.
- `overlays/nishir/` — cluster CA cert, tls component,
  secretGenerator from `lldap/.enc.env`.
- `overlays/nishir-tailnet/` — BYOD Envoy Gateway (`gateway.yaml`) exposing
  the UI at `lldap.i.shikanime.studio`; inherits `../nishir`.
