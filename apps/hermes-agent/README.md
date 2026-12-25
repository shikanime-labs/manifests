# hermes-agent

Hermes Agent gateway (`ghcr.io/shikanime-labs/machines/hermes-agent`) behind
the automata identity: Discord, Matrix, email, GitHub webhooks, cron and A2A.
The pod runs no commands itself. Its terminal backend is SSH to `catbox` as
`operator-6o`, checked against a pinned host key.

The `hermes-agent` Gateway publishes `automata.i.shikanime.studio` (dashboard
:9120, `/webhooks` :8644), `api.automata.i.shikanime.studio` (:8642) and
`a2a.automata.i.shikanime.studio` (:9900) on the `hermes-agent-gateway` tailnet
device. GitHub reaches `/webhooks` through the envoy-gateway funnel Ingress
(`automata-webhook.taila659a.ts.net`).

## Layout

- `base/` — StatefulSet with the 64Gi `data` claim on `/var/hermes`, Service,
  HTTPRoutes, NetworkPolicy, VPA. An init container links the image's plugins
  into `~/.hermes/plugins`.
- `overlays/nishir/` — certificate, Gateway, settings (`hermes-agent/`), the
  account secrets (`hermes-agent/.enc.env`) and the SSH login
  (`hermes-agent-ssh/`).
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, tailnet hostnames.

## State

`HERMES_MANAGED` makes Hermes refuse settings changes: edit
`overlays/nishir/hermes-agent/` instead. Everything else lives on the claim,
including sessions, memory, the vault, Matrix keys, cron jobs and skills.
Shared skills are a checkout of `shikanime-labs/skills` in
`/var/hermes/skills`.

Never run a second agent with the same accounts: both would answer, and two
clients on one Matrix device break its encryption.
