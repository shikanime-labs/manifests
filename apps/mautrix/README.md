# Mautrix

Matrix bridge suite (dock.mau.dev/mautrix/*) for the shikanime office Matrix
deployment. Each bridge is its own base/overlays app: a single-replica
Deployment serving the appservice API on a per-bridge port, with SOPS-encrypted
config/doublepuppet/registration secrets and a tailnet Ingress per bridge. The
same registration and doublepuppet secrets are projected into synapse's
startup-config, so every bridge registers as an appservice on boot. Members:

- `discord` — Discord (port 29334, media via the synapse gateway)
- `googlechat` — Google Chat (port 29320, metrics + VMServiceScrape)
- `linkedin` — LinkedIn (port 29341)
- `meta` — Meta Messenger, WhatsApp and Instagram (port 29319)
- `signal` — Signal (port 29328)
- `slack` — Slack (port 29335)
- `twitter` — Twitter/X (port 29327)
- `whatsapp` — WhatsApp (port 29318)
- `components/monitoring/` — shared VMRule component
- `discord-postgres`, `googlechat-postgres`, `linkedin-postgres`,
  `meta-postgres`, `signal-postgres`, `slack-postgres`, `twitter-postgres`,
  `whatsapp-postgres` — one Postgres per bridge

The bridges keep their data in Postgres. `/data` is an `emptyDir` that only
holds log files, which also go to stdout, and is lost with the pod. The strategy
is `Recreate`: two copies of a bridge must never run on the same account.

All bridges expose their API at `matrix-<name>.taila659a.ts.net`.
