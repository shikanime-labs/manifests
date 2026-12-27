# metatube

Metatube server (ghcr.io/metatube-community/metatube-server): the metadata
backend consumed by jellyfin — the NetworkPolicy admits only the jellyfin pod on
http. A two-replica Deployment fronted by the Service :80 → container :8080;
scraped metadata lives in Postgres (`apps/metatube-postgres`). Scraping routes
through HTTP(S)_PROXY (<https://secure.mse.waseda.ac.jp>).

## Layout

- `base/` — Deployment, Service, HTTPRoutes, NetworkPolicy, VPA.
- `components/postgres/` — Postgres DSN from the `metatube-postgres-app` Secret.
- `overlays/nishir/` — Certificate, Gateway, postgres component, the
  `metatube-env` Secret.
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, tailnet hostname.
