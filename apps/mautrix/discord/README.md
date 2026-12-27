# Discord

Mautrix bridge linking Matrix to Discord, running dock.mau.dev/mautrix/discord
as a single-replica Deployment. Serves the appservice API on :29334 with
live/ready probes under /_matrix/mau/*. Config, double-puppet, and registration
files are SOPS-encrypted secrets mounted read-only into /data; the same secrets
are projected into synapse's startup-config so the bridge registers as an
appservice. An extra `matrix-discord-media` hostname on the synapse gateway
routes direct Discord media downloads to the bridge.

## Layout

- `base/` — deploy.yaml, svc.yaml (http :29334), netpol.yaml (synapse only),
  vpa.yaml.
- `components/postgres/` — Postgres credentials and a read-only TLS mount.
- `overlays/nishir/` — Certificate, Gateway, database password.
- `overlays/nishir-tailnet/` — config/doublepuppet/registration secretGenerator,
  tailscale Ingresses `matrix-discord` and `matrix-discord-media`, netpol for
  tailscale-system.
