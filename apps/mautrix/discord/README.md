# discord

Mautrix bridge linking Matrix to Discord, running dock.mau.dev/mautrix/discord
as a single-replica Deployment. Serves the appservice API on :29334 with
live/ready probes under /_matrix/mau/*. Config, double-puppet, and registration
files are SOPS-encrypted secrets mounted read-only into /data; the same secrets
are projected into synapse's startup-config so the bridge registers as an
appservice. An extra `matrix-discord-media` hostname on the synapse gateway
routes direct Discord media downloads to the bridge.

## Layout

- `base/` — Deployment, Service (http :29334), HTTPRoutes, NetworkPolicy
  (synapse only), VPA.
- `components/postgres/` — the database in `discord-postgres` over TLS, login
  from the `mautrix-discord-postgres-app` Secret.
- `overlays/nishir/` — Certificate, Gateway, database login.
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, tailnet hostname, and
  the config, doublepuppet and registration Secret.
