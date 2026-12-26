# hermes-agent

Hermes Agent gateway (`ghcr.io/shikanime-labs/machines/hermes-agent`) behind
the automata identity: Discord, Matrix, email, GitHub webhooks, cron and A2A.
It runs its commands inside the pod, with the tools of the image. Work that
needs a machine goes to one of the eight nishir hosts over A2A.

The `hermes-agent` Gateway publishes `automata.i.shikanime.studio` (webapp
:9120, `/webhooks` :8644), `api.automata.i.shikanime.studio` (:8642) and
`a2a.automata.i.shikanime.studio` (:9900) on the `automata-gateway` tailnet
device. GitHub reaches `/webhooks` through the envoy-gateway funnel Ingress
(`automata-webhook.taila659a.ts.net`).

## Layout

- `base/` — StatefulSet with the 64Gi `data` claim on `/var/hermes`, Service,
  HTTPRoutes, NetworkPolicy, ServiceAccount, VPA.
- `overlays/nishir/` — certificate, Gateway, settings (`hermes-agent/`) and the
  account secrets (`hermes-agent/.enc.env`).
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, tailnet hostnames.

## Access

- Cluster: the `hermes-agent` ServiceAccount holds the `automata` roles from
  `configs/tailscale/overlays/nishir/rbac.yaml`.
- GPU: the pod runs on the UM880 nodes and is privileged, which opening
  `/dev/dri` needs here. Voice messages are transcribed by whisper.cpp through
  Vulkan. Piper speaks on the CPU: it only accelerates on NVIDIA.
- Machines: the egress proxies in `configs/tailscale/overlays/nishir/svc.yaml`
  reach the eight hosts on 9900 (A2A) and 8642 (API server, used by Hermes
  peers), as the tailnet policy allows.

## State

`HERMES_MANAGED` makes Hermes refuse settings changes: edit
`overlays/nishir/hermes-agent/` instead. Everything else lives on the claim,
including sessions, memory, the vault, Matrix keys, cron jobs and skills.
Shared skills are a checkout of `shikanime-labs/skills` in
`/var/hermes/skills`. The coder, designer and reviewer profiles and the plugins
come from there too: the agent installs and updates them with `sks-selfupdate`.
Only the list of enabled plugins is in `config.yaml`.

The image holds Hermes, its tools and the Whisper model, so the pod has no init
container. Hermes hides `GITHUB_TOKEN` from the commands it runs, so `gh` and
git log in with `hosts.yml`, which `GH_CONFIG_DIR` points to. A new token goes
in both `hosts.enc.yaml` and `.enc.env`.

Never run a second agent with the same accounts: both would answer, and two
clients on one Matrix device break its encryption.
