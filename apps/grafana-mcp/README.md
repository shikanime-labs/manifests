# grafana-mcp

Grafana's MCP server, read-only. The inference gateway serves it at
`https://inference.i.shikanime.studio/mcp/grafana`.

The Grafana operator creates its Viewer service account and writes the token to
the `grafana-mcp-token` Secret. The server has no login of its own, so the
NetworkPolicy lets in only Envoy, and vmagent on the metrics port.

It serves HTTPS with a certificate from the cluster CA, which the gateway
checks. It can't ask for a client certificate.

## Layout

- `base/` — Deployment, Service, GrafanaServiceAccount, NetworkPolicy, VPA.
- `components/monitoring/` — scrape, alerts, NetworkPolicy for vmagent.
- `components/tls/` — serving certificate.
- `overlays/nishir/` — Certificate, both components.
