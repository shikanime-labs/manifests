# Manifests

Kubernetes manifests and GitOps configurations for Shikanime infrastructure,
managed via FluxCD and structured around Kustomize.

**Language:** YAML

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
- **Observability:** VictoriaMetrics stack + Grafana (exposed over Tailscale)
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
  `apps/lldap/overlays/nishir/lldap/.enc.env`.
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

## Commit Style

- Plain-text capitalized title, no conventional-commit prefix
- Body with labels: `Design:`, `Related:`, `Closes #`
- Every commit carries trailers:
  `Signed-off-by: Shikanime Deva <william.phetsinorath@shikanime.studio>` and
  `Co-authored-by: Automata <automata@shikanime.studio>` (gitlint CC1 rejects
  commits without Signed-off-by)
- Keep Markdown lines wrapped at 80 columns and run `nix fmt` (treefmt) on the
  whole tree: the tree is format-clean and a run is a no-op. The formatter may
  re-indent a `.enc.yaml`, which still decrypts afterwards. Never sort its keys:
  that breaks its MAC. The `gitlint` commit-msg hook enforces the title style
  locally.

## PR Workflow

- Branch fresh off latest `origin/main`; rebase before submitting.
- Verify with `kustomize build` before shipping (fleet sweep: build every
  directory containing a `kustomization.yaml`).
- `main` requires the merge queue: after approval and green checks, arm the PR
  with `gh pr merge N --match-head-commit <head sha>`; the queue runs
  `Integration` on the batch and squash-merges. Read the mergeCommit oid once
  the PR is merged and reset local main to `origin/main` afterwards.
- The fix is the commit: Flux reverts a live `kubectl patch` at the next
  reconcile (suspend the Kustomization only for interim relief). A running
  object with no manifest in this repo is drift — never build on it, and ask
  before deleting it.
- Bot PRs: the reviewer takes the lead — the bot author never acts on
  review comments, so apply the verdict at review time (approve and arm clean PRs,
  fix or close broken ones) instead of commenting and waiting.

## Environment

This repository ships a `.envrc` for direnv. Run `direnv allow` once after
cloning; direnv then loads the Nix flake dev shell automatically on every
directory change (`.envrc` runs
`use flake . --accept-flake-config --no-pure-eval`). Without direnv, enter
the same shell manually with `nix develop`.
