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

- `base/` — StatefulSet with the 64Gi `data` claim on `/var/lib/hermes`, Service,
  NetworkPolicy, ServiceAccount, VPA.
- `components/` — what the agent can run without:
  - `a2a/`, `api-server/`, `webapp/`, `webhook/` — port, Service entry and
    HTTPRoutes of each server. `api-server/` also holds the health probes.
  - `browser/` — shared memory for Brave.
  - `email/`, `github/` — accounts, from secrets the overlay generates.
  - `matrix/` — encrypted rooms on `synapse`.
  - `nix/` — settings of the Nix in the image.
- `overlays/nishir/` — certificate, Gateway, hostnames, settings
  (`hermes-agent/`) and the account secrets.
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, tailnet hostnames.

## Access

- Cluster: the `hermes-agent` ServiceAccount reads the cluster, except secrets.
  It creates and enters pods in `shikanime-automata`. In the other `shikanime`
  namespaces it can only restart and scale apps
  (`configs/default/overlays/nishir/rbac.yaml`).
- Voice: the inference gateway transcribes (`openai/whisper-large-latest`, see
  `apps/whisper-cpp`). If it fails, Whisper runs in the pod on the CPU, as does
  Piper.
- Machines: the egress proxies in `configs/tailscale/overlays/nishir/svc.yaml`
  reach the machines on 9900 (A2A) and 8642 (API server, used by Hermes
  peers), as the tailnet policy allows.

## Desktop

Hermes starts an Xfce screen when it first uses the browser or computer use, and
stops it after 30 idle minutes. Watch it or take it over from the Screen pane of
the webapp, after signing in. The screen has no port of its own. Brave keeps its
logins in `/var/lib/hermes/bot-desktop/browser-profile`, so whoever can use the
webapp can use those accounts.

## State

`HERMES_MANAGED` makes Hermes refuse settings changes: edit
`overlays/nishir/hermes-agent/` instead. Everything else lives on the claim,
including sessions, memory, the vault, Matrix keys, cron jobs and skills.
The default profile loads no catalog skill. It keeps the main conversation and
hands work to the `orchestrator` profile with a card on the Hermes board, which
runs the coder, designer and reviewer profiles and reports one result.
`SOUL.md` tells it how to install and update the profiles and their skills from
`shikanime-labs/skills`. Each profile needs its own
`INFERENCE_API_KEY` in its `.env`, set by hand. A GitHub webhook starts the
default profile, which decides whether the event needs work and writes the
request for the orchestrator. Only the list of enabled plugins is in
`config.yaml`.

The image holds Hermes and its tools, so the pod has no init container. Hermes
hides `GITHUB_TOKEN` from the commands it runs, so `gh` and git log in with
`hosts.yml`. A new token goes in both `hosts.enc.yaml` and `.enc.env`.

`HERMES_HOME` is `/var/lib/hermes`. The commands Hermes runs get
`/var/lib/hermes/home` as their `HOME`, so the `gh` and himalaya settings are
mounted in its `.config`. Each profile's `home` is a link to that folder.

A new claim needs `cron`, `logs`, `memories`, `sessions` and `home/.config`
before the first start: `HERMES_MANAGED` stops Hermes from creating the first
four, and Kubernetes would create the last one as root. They and the claim's
own folder must belong to 65532, or Hermes refuses its control socket.
It also needs `home/Documents/Obsidian Vault`, owned by 65532, for the mount
below.

The Obsidian vault, which Syncthing sends to the other devices, is mounted there
from the folder `Obsidian` of the volume `obsidian-data`, because Longhorn
resets the permissions of a volume's root. Syncthing runs as 1000 and Hermes as
65532, so they share group 1000: both run with umask 002, the vault's folders
are setgid and group-writable, and Syncthing ignores permissions in that folder.

Never run a second agent with the same accounts: both would answer, and two
clients on one Matrix device break its encryption.

## Nix

The container's disk is read-only. `components/nix/hermes-agent-nix/overlay.py`
starts Hermes in a user and mount namespace of its own, with a writable layer
over `/nix`, so Hermes can build and download there. The layer is an `emptyDir`
that each start empties, so a restart starts again from the image. Nix deletes
unused paths when the server has less than 100 GiB free. Its settings are in
`nix.conf` in the same folder.

Only Hermes and the commands it runs see the layer: in `kubectl exec`, `/nix`
stays read-only. If the layer can't be mounted, Hermes starts without it and
logs why. The mount needs the `browser.json` seccomp profile of
`shikanime-labs/machines` to allow mount namespaces and `mount`.

Builds run without a sandbox, which needs more rights. A build can read what
Hermes can read, and can change Hermes's own programs until the next restart.
