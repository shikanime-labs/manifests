# linkedin

Mautrix bridge linking Matrix to LinkedIn, running dock.mau.dev/mautrix/linkedin
as a single-replica Deployment. Serves the appservice API on :29341 with
live/ready probes under /_matrix/mau/*. Config, double-puppet, and registration
files are SOPS-encrypted secrets mounted read-only into /data; the same secrets
are projected into synapse's startup-config so the bridge registers as an
appservice.

## Layout

- `base/` — Deployment, Service (http :29341), HTTPRoutes, NetworkPolicy
  (synapse only), VPA.
- `components/postgres/` — the database in `linkedin-postgres` over TLS, login
  from the `mautrix-linkedin-postgres-app` Secret.
- `overlays/nishir/` — Certificate, Gateway, database login.
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, tailnet hostname, and
  the config, doublepuppet and registration Secret.
