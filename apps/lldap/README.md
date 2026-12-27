# lldap

LDAP identity store for the platform: a three-replica Deployment serving LDAP on
:3890 with env from the SOPS-encrypted `lldap-env` Secret
(`lldap-env/.enc.env`). Headless Service (no ClusterIP), data in Postgres
(`apps/lldap-postgres`), and NetworkPolicies that admit authelia, jellyfin and
syncthing on the ldaps port.

The web UI (port 17170, named `http`) is exposed over the tailnet at
`https://lldap.i.shikanime.studio` via a BYOD Envoy Gateway (Gateway in the
nishir overlay, GatewayClass and EnvoyProxy in the tailnet one), with TLS from
the `studio-shikanime-i-lldap` cert-manager Certificate.

## Layout

- `base/` — Deployment, PodDisruptionBudget, Service (headless, ldap and http),
  HTTPRoutes, VPA.
- `components/postgres/` — the database in `lldap-postgres` over TLS, login from
  the `lldap-postgres-app` Secret.
- `components/tls/` — ldaps port 6360 on the Service, serving certificate,
  NetworkPolicy.
- `overlays/nishir/` — Certificate, Gateway, NetworkPolicy for Envoy, both
  components, the `lldap-env` Secret.
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, the tailnet's
  HTTPRoutes and TCPRoute.
