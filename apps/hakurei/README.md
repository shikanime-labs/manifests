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

The Deployment has one replica and stops it before starting the next one: two
servers must never run the same battle. Each deployment therefore disconnects
players for a few seconds, and the client reconnects to the saved battle.

## Sign-in

The server accepts only ID tokens that Authelia issued to the `hakurei` client,
and doesn't start when it can't load Authelia's keys (`SSO_FAIL_CLOSED`). The
client is public and uses PKCE. Its redirect URI is
`http://127.0.0.1:48211/callback`.

## Layout

- `base/` — Deployment, Service.
- `components/oidc/` — requires sign-in.
- `components/postgres/` — connects to the database.
- `overlays/nishir/` — the Authelia address and the default scenario.

The hostname, certificate, gateway and network policies live outside the virtual
cluster, in [hakurei-vcluster](../hakurei-vcluster).
