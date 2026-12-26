# Metatube

Metatube server (ghcr.io/metatube-community/metatube-server 1.4.1): the metadata
backend consumed by jellyfin — the NetworkPolicy admits only the jellyfin pod on
http. A two-replica Deployment fronted by the Service :80 → container :8080;
scraped metadata lives in Postgres (`metatube-postgres`). Scraping routes
through HTTP(S)_PROXY (<https://secure.mse.waseda.ac.jp>).

## Layout

- `base/` — Deployment (Postgres DSN from the `metatube-postgres-env` Secret),
  Service, NetworkPolicy, VPA, HTTPRoutes `metatube` and `metatube-redirect`.
- `overlays/nishir/` — Certificate `studio-shikanime-i-metatube` from the
  studio-shikanime ClusterIssuer, Gateway `metatube`, `patch-deploy.yaml`
  wiring the SOPS `metatube-env` Secret into the Deployment.
- `overlays/nishir-tailnet/` — tailscale EnvoyProxy LB behind the HTTPRoutes at
  `metatube-gateway.taila659a.ts.net`, `nishir-media` labels.
