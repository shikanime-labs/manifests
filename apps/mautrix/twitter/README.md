# Twitter

Mautrix bridge linking Matrix to Twitter/X, running dock.mau.dev/mautrix/twitter
as a single-replica Deployment. Serves the appservice API on :29327 with
live/ready probes under /_matrix/mau/*. Config, double-puppet, and registration
files are SOPS-encrypted secrets mounted read-only into /data; the same secrets
are projected into synapse's startup-config so the bridge registers as an
appservice.

## Layout

- `base/` — deploy.yaml, svc.yaml (http :29327), netpol.yaml (synapse only),
  vpa.yaml.
- `components/postgres/` — Postgres credentials and a read-only TLS mount.
- `overlays/nishir/` — Certificate, Gateway, database password.
- `overlays/nishir-tailnet/` — config/doublepuppet/registration secretGenerator,
  tailscale Ingress `matrix-twitter`, netpol for tailscale-system.
