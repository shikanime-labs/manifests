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
  NetworkPolicy, ServiceAccount, VPA.
- `components/` — what the agent can run without:
  - `a2a/`, `api-server/`, `webapp/`, `webhook/` — port, Service entry and
    HTTPRoutes of each server. `api-server/` also holds the health probes.
  - `browser/` — shared memory for Brave.
  - `email/`, `github/` — accounts, from secrets the overlay generates.
  - `matrix/` — encrypted rooms on `synapse`.
- `overlays/nishir/` — certificate, Gateway, hostnames, settings
  (`hermes-agent/`) and the account secrets.
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, tailnet hostnames.

## Access

- Cluster: the `hermes-agent` ServiceAccount holds the `automata` roles from
  `configs/tailscale/overlays/nishir/rbac.yaml`.
- Voice: the inference gateway transcribes (`openai/whisper-large-latest`, see
  `apps/whisper-cpp`). If it fails, Whisper runs in the pod on the CPU, as does
  Piper.
- Machines: the egress proxies in `configs/tailscale/overlays/nishir/svc.yaml`
  reach the eight hosts on 9900 (A2A) and 8642 (API server, used by Hermes
  peers), as the tailnet policy allows.

## Desktop

Hermes starts an Xfce screen when it first uses the browser or computer use, and
stops it after 30 idle minutes. Watch it or take it over from the Screen pane of
the webapp, after signing in. The screen has no port of its own. Brave keeps its
logins in `/var/hermes/bot-desktop/browser-profile`, so whoever can use the
webapp can use those accounts.

## State

`HERMES_MANAGED` makes Hermes refuse settings changes: edit
`overlays/nishir/hermes-agent/` instead. Everything else lives on the claim,
including sessions, memory, the vault, Matrix keys, cron jobs and skills.
Skills, plugins and the coder, designer and reviewer profiles come from
`shikanime-labs/skills`: the agent installs and updates them with
`sks-selfupdate`. The webhooks need `sks-triage` and the other skills they name.
Only the list of enabled plugins is in `config.yaml`.

Hermes hides `GITHUB_TOKEN` from the commands it runs, so `gh` and git log in
with `hosts.yml`. A new token goes in both `hosts.enc.yaml` and `.enc.env`.

`HERMES_HOME` is `/var/hermes`. The commands Hermes runs get
`/var/hermes/home` as their `HOME`, so the `gh` and himalaya settings are
mounted in its `.config`. Each profile's `home` is a link to that folder.

On a new claim, two init containers prepare what Hermes needs to start: the
owner of the claim's folder, the folders that `HERMES_MANAGED` stops Hermes from
creating, a clone of `shikanime-labs/skills` in `home/skills` and the three
profiles. On an existing claim they change nothing. Still missing on a new
claim: `INFERENCE_API_KEY` in each profile's `.env`, the ponytail plugin, the
cron jobs, the vault, and all sessions and memory, Matrix keys included.

Never run a second agent with the same accounts: both would answer, and two
clients on one Matrix device break its encryption.
