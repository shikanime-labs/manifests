# Honcho Deriver

Standalone Honcho deriver worker: drains the deriver queue and derives
per-peer observations, summaries, and working representations. Runs
upstream's `python -m src.deriver` from the same digest-pinned image as
honcho, against the same postgres. A separate app so its pods carry
`app.kubernetes.io/instance: honcho-deriver` and can never be selected
by the honcho Service (the endpoint black-hole incident in #2200).

## Layout

- `base/` — Deployment with metrics port 9090, VPA, deny-ingress netpol.
- `components/monitoring/` — VMPodScrape on the metrics port, vmagent netpol.
- `components/postgres/` — Postgres credentials from
  `honcho-deriver-postgres-app`, TLS from `honcho-postgres-tls`, and a
  verify-full DSN to `honcho-rw.shikanime-postgres`.
- `overlays/nishir/` — namespace, monitoring and postgres components, LLM key
  and Postgres secret generators.
- `overlays/nishir-tailnet/` — namespace + workload labels + config.toml.
