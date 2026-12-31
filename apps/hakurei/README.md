# hakurei

Game server of [Hakurei](https://github.com/shikanime-studio/hakurei), a gRPC
service on :50051, at `https://hakurei.i.shikanime.studio` on the shared `nishir`
Gateway. Everything of the game is in the `hakurei` namespace: this server, its
database [hakurei-postgres](../hakurei-postgres), its switches
[hakurei-flagd](../hakurei-flagd) and its download server
[hakurei-downloads](../hakurei-downloads).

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
The two database instances are on different nodes too, so whichever machine is
lost, the rest can carry on:

- **A server's machine:** clients reconnect to the other server in seconds.
- **The database's machine:** battles pause for one to three minutes, until
  Kubernetes notices and the second instance takes over. Then they go on.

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

Players use their Shikanime Studio account, from
[Accounts](https://github.com/shikanime-studio/websites/tree/main/apps/accounts)
at `accounts.shikanime.studio`, and not nishir's Authelia. The server accepts
only ID tokens that Accounts issued to the `hakurei` client, and doesn't start
when it can't load the keys of Accounts (`SSO_FAIL_CLOSED`).

The client is public and uses PKCE. Its redirect URI is
`http://127.0.0.1:48211/callback`. Nobody can sign in until it is registered in
Accounts, with `apps/accounts/scripts/register-client.mjs --public` there.

## Layout

- `base/` — Deployment, PodDisruptionBudget, Service, HTTPRoute,
  BackendTrafficPolicy, NetworkPolicy, VPA.
- `components/flagd/` — reads the switches from flagd.
- `components/monitoring/` — the alert for a database that can't be used.
- `components/oidc/` — requires sign-in.
- `components/otel/` — sends traces and metrics to the collector.
- `components/postgres/` — connects to the database.
- `overlays/nishir/` — the address of Accounts and the hostname.
