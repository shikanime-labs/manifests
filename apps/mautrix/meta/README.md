# Meta

Mautrix bridge linking Matrix to Meta Messenger (WhatsApp and Instagram),
running dock.mau.dev/mautrix/meta as a single-replica Deployment. Serves the
appservice API on :29319 with live/ready probes under /_matrix/mau/*. Config,
double-puppet, and registration files are SOPS-encrypted secrets mounted
read-only into /data; the same secrets are projected into synapse's
startup-config so the bridge registers as an appservice.

## Layout

- `base/` — deploy.yaml, svc.yaml (http :29319), netpol.yaml (synapse only),
  vpa.yaml.
- `components/postgres/` — Postgres credentials and a read-only TLS mount.
- `overlays/nishir/` — Certificate, Gateway, database password.
- `overlays/nishir-tailnet/` — config/doublepuppet/registration secretGenerator,
  tailscale Ingress `matrix-meta`, netpol for tailscale-system.
