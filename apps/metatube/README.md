# metatube

Metatube server (ghcr.io/metatube-community/metatube-server 1.4.1): the metadata
backend consumed by jellyfin — the NetworkPolicy admits only the jellyfin pod on
http. A two-replica Deployment fronted by the Service :80 → container :8080;
scraped metadata lives in Postgres (`apps/metatube-postgres`). Scraping routes
through HTTP(S)_PROXY (<https://secure.mse.waseda.ac.jp>).

## Layout

- `base/` — Deployment, Service, NetworkPolicy, VPA.
- `components/postgres/` — Postgres DSN from the `metatube-postgres-env` Secret.
- `overlays/nishir/` — `metatube` Secret (.enc.env).
- `overlays/nishir-tailnet/` — Tailscale Ingress, `nishir-media` labels.
