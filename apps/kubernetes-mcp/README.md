# kubernetes-mcp

Kubernetes MCP server, read-only. The inference gateway serves it at
`https://inference.i.shikanime.studio/mcp/kubernetes`.

Its ServiceAccount has the built-in `view` role, plus nodes, volumes, storage
classes, custom resource definitions and usage metrics. It can't read Secrets.
The server has no login of its own, so the NetworkPolicy lets in only Envoy, and
vmagent on the metrics port.

It serves HTTPS with a certificate from the cluster CA, which the gateway
checks. It can't ask for a client certificate.

## Layout

- `base/` — Deployment, Service, ServiceAccount and its ClusterRole,
  NetworkPolicy, VPA.
- `components/monitoring/` — scrape, alerts, NetworkPolicy for vmagent.
- `components/tls/` — serving certificate.
- `overlays/nishir/` — Certificate, both components.
