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
- `overlays/nishir/` — namespace, monitoring component, LLM key secret
  generator (stable name; DB credentials come from the stable
  `honcho-postgres-env` secret).
- `overlays/nishir-tailnet/` — namespace + workload labels + config.toml.
