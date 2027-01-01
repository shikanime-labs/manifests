# Manifests

Kubernetes manifests and GitOps configurations for Shikanime infrastructure,
managed via FluxCD and structured around Kustomize.

**Language:** YAML

## Start here

A merge to `main` changes the live cluster within minutes. `release.yaml` moves
the branch `release-unstable` to it when its checks passed, and Flux applies
that branch. There is no test cluster in between.

1. Start from the newest `main`:

   ```sh
   git fetch origin
   git switch -c fix/<short-name> origin/main
   ```

   The name starts with `feat/`, `fix/`, `docs/`, `refactor/`, `test/`, `ci/`,
   `build/`, `perf/` or `chore/`, in small letters. GitHub refuses others.
   Without a network, start from what you have, and name that commit.

2. Get the tools with `direnv allow`, once, or with
   `nix develop --accept-flake-config --no-pure-eval`. When one tool is still
   missing, borrow it: `nix shell nixpkgs#<tool> -c <command>`.

3. Read `.agents/skills/manifests-change/SKILL.md`. It names the other
   skill for your task, and the traps. Open the files yourself: not every tool
   lists them.

4. Look before you write. Search the name with `git grep -n "<name>"`, read the
   whole file, then the closest file that does the same job, and copy its shape.

5. Change only what the task asks for. One pull request has one subject.

6. Run [Check](#check). Then read your own `git diff` once more.

7. Open the pull request, and stop there. A person decides on the merge.

**When you are not sure:**

- Never make up a name, an option, a version or a path. Look it up in this
  repository or in the documentation of the tool. If you can't find it, say so.
- The same check fails twice for the same reason: stop. Report the command, its
  last lines and what you tried.
- The files don't look as the task or this file says: trust the files, and say
  what differs.
- Write only what you ran and saw. "Not checked" is a good answer.

## Find the file

| To change | Look in |
| --- | --- |
| an app, for every cluster | `apps/<app>/base/` |
| a part that the app can run without | `apps/<app>/components/<feature>/` |
| an app on one cluster: address, secret, node | `apps/<app>/overlays/<cluster>/` |
| its address on the tailnet | `apps/<app>/overlays/<cluster>-tailnet/` |
| an operator, such as Longhorn | `infrastructure/<operator>/` |
| settings of an operator, storage classes | `configs/<operator>/` |
| namespaces, shared volumes, pod defaults | `configs/default/` |
| what a cluster runs | `clusters/<cluster>/` |
| cloud resources, such as backup buckets | `alchemy.run.ts` |

One file holds one kind, named after its short name: `deploy.yaml`, `svc.yaml`,
`netpol.yaml`. Each file is listed in the `kustomization.yaml` beside it, sorted.
Good apps to copy: `apps/metatube` with `apps/metatube-postgres` (web app and
database), `apps/maintainerr` (volume and sign-in), `apps/whisper-cpp` (GPU).

## Check

Compare what the cluster gets, before and after:

```sh
git worktree add --detach /tmp/manifests-main origin/main
kustomize build /tmp/manifests-main/apps/<app>/overlays/<overlay> >/tmp/before.yaml
kustomize build apps/<app>/overlays/<overlay> >/tmp/after.yaml
diff /tmp/before.yaml /tmp/after.yaml
git worktree remove /tmp/manifests-main
```

Every line of the diff must be one that you wanted. For a refactor there is none.
Then build everything, and format:

```sh
find apps infrastructure configs clusters -name kustomization.yaml \
  -not -path '*/components/*' | while read -r k; do
  kustomize build "$(dirname "$k")" >/dev/null || echo "FAIL $k"
done
nix fmt
git status --short
```

- No line may say `FAIL`, and `git status` shows only your files.
- A component doesn't build alone. Build an overlay that uses it.
- A new address of an app with sign-in also needs its callback in the encrypted
  settings of Authelia. Say so, and ask the maintainer for it.
- A changed pod template restarts the app, and so does a changed secret or
  config file. Say in the pull request which apps restart.

## Commit and pull request

```text
Say what changes, capitalized, at most 72 characters

Why it was needed, and what someone would not see in the diff. Lines of at
most 80 characters.

Related: https://github.com/shikanime-labs/manifests/pull/12
```

- Commit with `git commit -s`. It adds the `Signed-off-by` line, and the Git
  hook refuses a commit without it. No `feat:` or `fix:` before the title. An
  agent adds one `Co-authored-by` line below it, with its own name, and what else
  its tool asks for.
- A hook refuses the commit: fix what it names. Never use `--no-verify`.
- Push with `git push -u origin HEAD`, then `gh pr create --base main`. The
  title is the commit's. The body says why, what changes, what restarts or moves
  when it's merged, and which checks you ran.
- A draft skips nearly all checks. Mark it ready before you trust a green result.
- `main` needs green checks and goes through the merge queue. No approval is
  needed, but a person says yes to each merge.
- A bot never answers comments. When you review its pull request, give the verdict
  at once: approve a clean one, and fix or close a broken one.
- Write whole addresses after `Related:`, not `#12`.

## Ask first

Do none of these without a clear yes in this task:

- Merge, push to `main`, force-push to a branch that isn't yours, or go around a
  required check.
- Delete data, or something that only looks unused. It may be kept on purpose.
- Delete a volume, a claim, a backup, a database or an account.
- Restart or move a database, the sign-in service, DNS or storage.
- Change a live object by hand, or suspend Flux. Flux undoes such a change anyway:
  the fix is a commit.
- Loosen a network policy, a Pod Security label, a privilege or a sign-in.

## Never

- Commit a secret, or print one, not even a part of it.
- Edit a line of an `*.enc.*` file with an editor, not even a readable one. Its
  checksum breaks, and the app can't start. Without the key, stop and give the
  exact change to the maintainer.
- Sort the keys of an encrypted file. That breaks it in the same way.
- Write a value that only repeats the default of a chart or an app.

## Skills

Procedures live in `.agents/skills/<name>/SKILL.md`. Before any change, read
`.agents/skills/manifests-change/SKILL.md`. It says which other skill to read, what
to check, and what to ask first. Open the files yourself when your tool does
not list them.

The last word of a name says what the skill is for: `change` is the start of
every change, `authoring` writes or edits something, `migration` moves it,
`rollout` delivers it, and `recovery` repairs it.

Workflows that are the same in every repository, such as commits, pull requests
and reviews, live in `shikanime-labs/skills`. A lesson about this repository
goes into the matching skill here, in the same pull request.

## Top-Level Layout

The repository separates **what runs an app** from **what the platform
provides**. Conventions:

- The root-level directories are the **domain split**. Within each tree, every
  resource manifest is named `<short-kube-resource-name>.yaml` (e.g. `sts.yaml`,
  `svc.yaml`, `vpa.yaml`, `hr.yaml`, `netpol.yaml`, `pvc.yaml`,
  `recurringjob.yaml`).
- `apps/` — Application workloads. One directory per app; each holds the
  workload plus its Service/Ingress and per-cluster overlays.
- `infrastructure/` — Per-operator platform deployments. Mostly Flux
  `HelmRelease` (`*hr.yaml`) plus a `helmrepo.yaml` per source; some carry a
  base `ns.yaml`, `vpa.yaml`, and a `components/monitoring/` block.
- `configs/` — Global, operator-dependent configuration that is NOT tied to a
  single app: storage classes, recurring jobs, issuers, trust bundles,
  gatekeeper mutations, cluster-api machine templates. Consumed by
  `infrastructure/` and `clusters/`.
- `alchemy.run.ts` — Cloud resources outside the clusters, such as
  backup buckets, managed with Alchemy. Deployed by hand with
  `pnpm alchemy deploy`, not by Flux.
- `clusters/` — Cluster entrypoints that compose cluster base + components +
  selected app overlays.
- `skaffold.yaml` — Renderable profiles pointing at cluster overlay entrypoints.

### `apps/` (application workloads)

- `apps/<app>/base/` — What every deployment of the app shares
  (`Deployment`/`StatefulSet`, `Service`, `HTTPRoute`, `vpa.yaml`, `pvc.yaml` as
  needed). It names no database, sign-on or other app it depends on
- `apps/<app>/components/<feature>/` — Anything the app can run without, or that
  depends on something else or on another app in `apps/` (e.g. `postgres/`,
  `oidc/`, `tls/`, `gpu/`, `monitoring/`). A component owns all of its feature:
  env, ports, mounts, routes, policies and `namereference.yaml`
- `apps/<app>/overlays/<cluster>/` — What is specific to the environment:
  secrets, hostnames, issuers, certificates, node affinity and shared volumes
- `apps/<app>/overlays/<cluster>-tailnet/` — Tailnet flavor overlays

Nested examples:
`servarr/{lidarr,radarr,sonarr,whisparr}`, `mautrix/{discord,whatsapp,...}`.

### `infrastructure/` (operator/platform deployments)

- `infrastructure/<operator>/base/` — `helmrepo.yaml`, `*hr.yaml`
  (`HelmRelease`), `ns.yaml`, `vpa.yaml`
- `infrastructure/<operator>/components/monitoring/` — `vmservicescrape.yaml`
  and friends
- `infrastructure/<operator>/overlays/<cluster>/` — per-cluster HR patches
  (`patch-hr.yaml`)

### `configs/` (global operator-dependent config)

- `configs/<area>/base/` — shared resources (StorageClass, recurring jobs,
  issuers, mutations, machine templates)
- `configs/<area>/overlays/<cluster>/` — cluster-specific patches
- `configs/default/` — what is native to Kubernetes and needs no operator:
  namespaces, shared volumes, priority classes, network and pod policies.
  `base/` is the foundation of every cluster, `overlays/<cluster>/` adds what is
  specific to one

Examples: `cert-manager`, `cluster-api`, `gatekeeper`, `longhorn`,
`node-feature-discovery`, `tailscale`.

### `clusters/` (entrypoints)

- `clusters/<cluster>/base/` — Only Flux resources: `ks.yaml` applies the
  cluster's `configs/default/` overlay as `config-default`, next to Flux's own
  instance and alerts where the cluster defines them. A `ks.yaml` entry with no
  other dependency depends on `config-default`
- `clusters/<cluster>/components/` — Cluster-wide components (`tls/`,
  `tailscale/`, `longhorn/`, `monitoring/`, `gatekeeper/`, ...)
- `clusters/<cluster>/overlays/<overlay>/` — Build entrypoints composing base +
  components + app overlays

## Clusters

- `nishir` — overlay: `tailnet`; components: amd-gpu-dra-driver,
  autoscaler, cert-manager, cluster-api, descheduler, envoy-ai-gateway,
  gatekeeper, intel-gpu-dra-driver, longhorn, monitoring, kubevirt,
  node-feature-discovery, tailscale, trust-manager
- `kishar` — overlay: `tailnet`; components: autoscaler, cert-manager
- `anshar` — overlay: `local`; components: autoscaler, cert-manager,
  envoy-gateway, local-path-provisioner. Portable development cluster: keep it
  free of the tailnet, Longhorn, encrypted files and host names

## Cluster Services

- **TLS/trust:** cert-manager issuers/certs + trust-manager `Bundle`
- **Tailnet ingress:** Tailscale Operator credentials
- **Storage:** Longhorn settings, storage class, recurring jobs
- **Observability:** VictoriaMetrics stack + Grafana (exposed over Tailscale);
  apps send OTLP to `opentelemetry-collector`, which stores traces in
  VictoriaTraces
- **VPA:** Every app and operator base includes `vpa.yaml` — the VPA controller
  must be present

## App Pattern

- Workload: `Deployment` or `StatefulSet` in `apps/<app>/base/`
- Network: `Service` + `HTTPRoute` in base; the cluster overlay sets the
  hostname and the parent Gateway
- Storage: STS `volumeClaimTemplates` and `pvc.yaml` carry their
  `storageClassName` (Longhorn classes) directly in base — overlays never
  patch the class. Standalone `pvc.yaml` covers claims shared across
  workloads (e.g. `syncthing` shared data RWX under
  `configs/default/overlays/<cluster>`).
  Kustomize replaces VCT list entries: an overlay VCT patch must restate
  every field, it does not field-merge with base.
  PVC/PV sizes grow to the next power of two above measured live usage —
  never speculative multiples (verify with `df`/`du` in-cluster before
  sizing an expansion).
- HuggingFace caches: workloads that pull from the Hub mount a dedicated
  `cache-huggingface` claim at the tool's default path (`/root/.cache/huggingface`)
  — never override `HF_HOME` and never let the cache land on a read-only
  rootfs (the gatekeeper RO-root mutation is fleet-wide) or share a volume
  with model weights.
- Pod hardening: `configs/default/base/mutatingadmissionpolicy.yaml`
  changes the Kubernetes defaults for every new pod, so apps and chart values
  never restate them. A value the pod sets itself wins, and a container that sets
  `privileged: true` or `allowPrivilegeEscalation: true` keeps what it has. A
  container that writes outside its volumes and `/tmp` sets
  `readOnlyRootFilesystem: false`; add the app's name to the matching check in
  `configs/gatekeeper/base/constraints.yaml` in the same PR
- Namespace hardening: every `ns.yaml` sets its Pod Security labels. Gatekeeper
  only adds `restricted` where a label is missing, and never changes one
- Secrets/config: `*.enc.*` files fed into `secretGenerator`
- TLS: opt-in via `apps/<app>/components/tls/` — Certificate from the cluster CA
  issuer, policy wiring, and listener/service patches; the cluster overlay
  composes the component
- Resources in a base are one kind per file, named
  `<short-kube-resource-name>.yaml`, listed sorted. Several resources of one
  kind are separate documents in that file
- Monitoring: `components/monitoring/` carries the app's
  `vmservicescrape.yaml`, `netpol.yaml`, and `vmrule.yaml`; the overlay
  composes it via `components:` and owns the namespace. Every app that
  exposes a signal ships a VMRule — a metrics job it reports, or a log line
  it emits — and the rule keys on that signal: bare app name, one group,
  every alert carrying `labels.severity` and `annotations.summary`. The
  fleet rules cover the apps with no signal of their own; never key a rule
  on a series nothing reports. Monitoring is part of the app, not a
  follow-up.
- Probes target the pod's own port (named `tcpSocket.port`), never a
  secondary-CNI address: kubelet dials probes from the node network
  namespace, so a macvlan/br1 `host` times out forever and liveness then
  restart-loops a healthy pod.

## Overlay Conventions

- **Hostname split:** `overlays/nishir/` carries `*.i.shikanime.studio` ONLY;
  `overlays/nishir-tailnet/` carries `*.taila659a.ts.net` ONLY. Never duplicate
  a hostname across both.
- **Overlay inheritance:** `overlays/<cluster>-<overlay>/` (e.g.
  `nishir-tailnet`) builds on `resources: - ../<cluster>` — cluster-wide
  transforms (labels, patches) set in `overlays/<cluster>/` apply to every
  overlay flavor of that cluster. Transforms needed on ALL clusters belong in
  base; transforms only for one flavor go in that flavor's overlay.
- **Shared gateway:** web apps that every member may open attach to the `nishir`
  Gateway (`configs/envoy-gateway/overlays/nishir`) and need no certificate or
  tailnet hostname. An app that needs extra ports, a narrower audience, access
  from machines, or Funnel keeps its own Gateway. Never put a Funnel app on
  `nishir`: Tailscale forwards the visitor's Host header, so a stranger could
  reach every app behind it.
- **Tailnet hostnames append:** JSON6902 `op: add` on `path: /spec/hostnames/-`
  with a scalar `value:`. Never a list value (appends a nested list) and never
  `op: replace` on `/spec/hostnames` in tailnet overlays.
- **Component order:** components apply in the order listed, before the
  overlay's own patches, and a patch puts its list entries ahead of the ones
  already there. Reordering components can reorder a pod's env or volumes and
  restart it: compare the rendered output.
- **Patch placement:** every patch to a core kube resource (StatefulSet,
  Deployment, Service, ...) is a strategic-merge file `patch-<resource>.yaml`
  listed under `patches:`. JSON6902 inline entries (`patch: |-` + `target:`)
  are for CRDs and specific cases strategic merge cannot express (list
  appends like `env/-`, keyed lists without merge keys). Kustomize rewrites
  core-resource references to generated Secrets/ConfigMaps natively —
  `namereference.yaml` entries are only for CRDs.
- **Kustomize v5 gotchas:** a JSON6902 patch FILE must be a single ops-list doc
  (multidoc `{patch,target}` files fail to parse; multidoc ops-lists are
  order-dependent). `add` on an existing object member acts as replace (RFC
  6902). A component referencing a named probe port must declare that
  `containerPort` in the same patch tree.
- **Labels:** tailnet overlays carry the five-key `app.kubernetes.io` label set
  (`component`, `instance`, `name`, `part-of`, `version`) on resource metadata
  only, without `includeTemplates`: Flux's renderer also stamps that flag onto
  pod templates and `volumeClaimTemplates`, which are immutable on a live
  StatefulSet. Keep `version` synced to the base image tag — bump
  it in the same PR as any `newTag` change. Plain `nishir` overlays are
  label-free by pattern.
- **Resources lists sorted** in `kustomization.yaml`.
- **Netpol:** base keeps only transport-agnostic rules (deny-all ingress unless
  an intra-app flow exists); exposure rules (envoy ingress, vmagent scrapes)
  are appended by inline JSON6902 `patches:` entries in the overlay that owns
  the exposure path. Netpol is enforced cross-app, but envoy data-plane pods
  reach app pods even without a netpol ingress entry.
- **No dangling files:** every file must be referenced by its kustomization
  (`path:` / `files:` / `envs:` / inline).

## Inference apps

- `apps/inference/` — The Envoy AI Gateway: models, order of providers, keys and
  the Lua filters of each provider. One logical model per route rule, mapped to
  provider-native ids via `modelNameOverride`.
- `apps/gufo/` (chat), `apps/llama-cpp/` (embeddings) and `apps/whisper-cpp/`
  (speech) — Local GPU servers. Each brings its own backend in
  `components/inference/`.
- Control plane: `infrastructure/envoy-ai-gateway/` and
  `infrastructure/envoy-gateway/`.

## Secrets

The repo is kept open-source: SOPS encrypts **only selected fields**, not whole
files.

- SOPS uses per-app `encrypted_regex` rules (defined in `flake.nix`); only
  matched keys are ciphertext, the rest of the file stays plaintext.
- Encrypted files use the `*.enc.*` naming pattern (e.g. `.enc.env`,
  `config.enc.yaml`), including leading-dot files such as
  `apps/lldap/overlays/nishir/lldap-env/.enc.env`.
- Files in a format SOPS does not support (XML, TOML, PEM, ...) are encrypted
  whole and named `<name>.<ext>.enc.json` (e.g. `LDAP-Auth.xml.enc.json`). Map
  them to the original name in `secretGenerator`
  (`LDAP-Auth.xml=jellyfin-ldap/LDAP-Auth.xml.enc.json`): Flux picks the format
  from that key.
- Flux decrypts `.enc.*` transparently via its SOPS integration at reconcile
  time; no manual filename stripping is performed or committed.
- Secret files live in a **subfolder named after the secret** (e.g.
  `discord-webhook/.enc.env`, `receiver-token/.enc.env`).
- `clusters/<cluster>/overlays/<overlay>/` wires these into Flux
  `secretGenerator` entries (`discord-webhook`, `receiver-token` in
  `flux-system`).
- Never commit decrypted outputs — change the encrypted source instead.

## Learn more

- [Resource policy](docs/resource-policy.md): requests, limits and VPA
- [Alerting](docs/fleet-alerting.md): how alerts are written and sent
- [Hermes and Gufo speed](docs/hermes-performance.md): how to measure them, test a
  fix and roll it out
- [Development lifecycle](https://docs.shikanime.studio/contributing/lifecycle):
  from an idea to what runs
- [Checks](https://docs.shikanime.studio/contributing/ci): what GitHub runs, and
  when
- [Fix a failed check](https://docs.shikanime.studio/contributing/fix-a-failed-check)
