# lldap

LDAP identity store for the platform: a two-replica Deployment serving LDAP on
:3890 with env from the SOPS-encrypted `lldap-env` Secret
(`lldap-env/.enc.env`). Headless Service (no ClusterIP), data in Postgres
(`lldap-postgres`). No netpol in `base/` — `components/tls/` admits ldaps
from authelia/jellyfin/syncthing and `overlays/nishir/` admits http and
ldaps from envoy-gateway-system; nothing admits the ldap port.

The web UI (port 17170, named `http`) is exposed at
`https://lldap.i.shikanime.studio` by the BYOD `lldap` Gateway in
`overlays/nishir/gateway.yaml`, with TLS from the
`studio-shikanime-i-lldap` cert-manager Certificate. The tailnet overlay
fronts it with a tailscale EnvoyProxy at `lldap-gateway.taila659a.ts.net`
and adds an LDAPS TCPRoute on a TCP 6360 listener.

## Layout

- `base/` — deploy.yaml (3890 ldap + 17170 http, Postgres connection),
  svc.yaml (headless, ldap + http), httproute.yaml, vpa.yaml.
- `components/tls/` — adds an ldaps port (6360) to the Service and
  NetworkPolicy, patches the Deployment with serving certs.
- `overlays/nishir/` — cluster CA cert, tls component,
  secretGenerator `lldap-env` from `lldap-env/.enc.env`.
- `overlays/nishir-tailnet/` — tailscale EnvoyProxy + GatewayClass, LDAPS
  TCPRoute on a TCP 6360 Gateway listener, redirect HTTPRoute, hostname
  `lldap-gateway.taila659a.ts.net`; inherits `../nishir`.
