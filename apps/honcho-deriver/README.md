# honcho-deriver

Standalone Honcho deriver worker: drains the deriver queue and derives
per-peer observations, summaries, and working representations. Runs
upstream's `python -m src.deriver` from the same digest-pinned image as
honcho, against the same postgres. A separate app so its pods carry
`app.kubernetes.io/instance: honcho-deriver` and can never be selected
by the honcho Service (the endpoint black-hole incident in #2200).

## Layout

- `base/` — Deployment (two replicas, metrics :9090), NetworkPolicy (no
  ingress), VPA.
- `components/monitoring/` — scrape and NetworkPolicy for vmagent.
- `components/postgres/` — the database in `honcho-postgres` over TLS, login
  from the `honcho-deriver-postgres-app` Secret.
- `overlays/nishir/` — both components, model keys in the `honcho-deriver-env`
  Secret.
- `overlays/nishir-tailnet/` — `config.toml`.
