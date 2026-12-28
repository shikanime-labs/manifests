# hakurei

Game server of [Hakurei](https://github.com/shikanime-studio/hakurei), a gRPC
service on :50051. It runs in the `hakurei` namespace of its own virtual cluster,
[hakurei-vcluster](../hakurei-vcluster), next to its database,
[hakurei-postgres](../hakurei-postgres).

## Continuous deployment

Every push to the game's `main` branch moves the `latest` tag of
`ghcr.io/shikanime-studio/hakurei/hakurei-server`. In
`clusters/nishir/overlays/tailnet/`, the `hakurei` ResourceSetInputProvider reads
that tag's digest every 5 minutes, and the ResourceSet writes the digest into the
`apps-hakurei` Kustomization. Nothing is committed here for a new build.

To hold a version, set `digest` in `resourceset.yaml` to that build's digest. The
server migrates the database when it starts, so an older build may refuse to run
on a newer database.

A new server starts before the old one stops and takes over its battles. Clients
reconnect to the battle that they were in.

## Losing a machine

Two servers run on different nodes, and each can take over the other's battles.
The two database instances and the virtual cluster's API are on three different
nodes, so whichever machine is lost, the rest can carry on:

- **A server's machine:** clients reconnect to the other server in seconds.
- **The database's machine:** battles pause for one to three minutes, until
  Kubernetes notices and the second instance takes over. Then they go on.
- **The virtual cluster's machine:** running games go on, but nothing is
  replaced or updated until it is back.

## Switches

The server reads its feature switches from [hakurei-flagd](../hakurei-flagd) and
follows changes while it runs.

## Telemetry

The server sends traces and metrics over OTLP to nishir's
[OpenTelemetry collector](../../infrastructure/opentelemetry-collector). Its logs
are what the pod prints, which nishir's log agent collects. In Grafana, look for
the service `hakurei-server` in VictoriaTraces, the metrics `hakurei_*` and
`gameserver_*` in VictoriaMetrics, and the namespace `hakurei` in VictoriaLogs.

## Sign-in

The server accepts only ID tokens that Authelia issued to the `hakurei` client,
and doesn't start when it can't load Authelia's keys (`SSO_FAIL_CLOSED`). The
client is public and uses PKCE. Its redirect URI is
`http://127.0.0.1:48211/callback`. Nobody can sign in until that client is in
Authelia's configuration, which is encrypted: edit it with `sops` only.

## Layout

- `base/` — Deployment, Service.
- `components/flagd/` — reads the switches from flagd.
- `components/oidc/` — requires sign-in.
- `components/otel/` — sends traces and metrics to the collector.
- `components/postgres/` — connects to the database.
- `overlays/nishir/` — the Authelia address.

The hostname, route and network policies live outside the virtual cluster, in
[hakurei-vcluster](../hakurei-vcluster).
