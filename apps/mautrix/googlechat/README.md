# googlechat

Mautrix bridge linking Matrix to Google Chat, running
dock.mau.dev/mautrix/googlechat as a single-replica Deployment. Serves the
appservice API on :29320 with live/ready probes under /_matrix/mau/* and exposes
/metrics on :9100. Config, double-puppet, and registration files are
SOPS-encrypted secrets mounted read-only into /data; the same secrets are
projected into synapse's startup-config so the bridge registers as an
appservice.

## Layout

- `base/` — Deployment, Service (http :29320, metrics :9100), HTTPRoutes,
  NetworkPolicy (synapse only), VPA.
- `components/monitoring/` — scrape and NetworkPolicy for vmagent.
- `components/postgres/` — the database in `googlechat-postgres` over TLS, login
  from the `mautrix-googlechat-postgres-app` Secret.
- `overlays/nishir/` — Certificate, Gateway, database login.
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, tailnet hostname, and
  the config, doublepuppet and registration Secret.
