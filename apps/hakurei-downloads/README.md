# hakurei-downloads

Download server of [Hakurei](https://github.com/shikanime-studio/hakurei), at
`https://hakurei-downloads.i.shikanime.studio`. Players get the launcher there,
and the launcher gets the game and its updates. It runs in the `hakurei`
namespace of the virtual cluster [hakurei-vcluster](../hakurei-vcluster), next to
the game server, [hakurei](../hakurei).

The release is inside the image, so there is no storage and no secret. Every push
to the game's `main` branch moves the `latest` tag of
`ghcr.io/shikanime-studio/hakurei/hakurei-downloads`, and the `hakurei-downloads`
ResourceSet deploys its digest, as for the game server.

## Sign-in

Anyone who reaches the server gets the launcher. The game and its art need an ID
token that Authelia issued to the `hakurei` client, the same one as for the game
server. The server doesn't start while it can't reach Authelia.

## Layout

- `base/` — Deployment, Service.
- `components/oidc/` — requires sign-in.
- `overlays/nishir/` — the addresses of the game server and Authelia.

The hostname, route and network policy live outside the virtual cluster, in
[hakurei-vcluster](../hakurei-vcluster).
