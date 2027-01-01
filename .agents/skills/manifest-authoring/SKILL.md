---
name: manifest-authoring
description: >-
  Use when authoring or editing Kubernetes manifests in a shikanime repo:
  one-kind-per-file naming, sorted resources lists, base/overlays shape, labels,
  pod-port probes, YAGNI on new abstractions.
version: 0.3.0
author: Hermes Agent
license: Apache-2.0
metadata:
  hermes:
    tags:
      - kubernetes
      - manifests
      - kustomize
      - flux
      - yaml
      - shikanime-labs
      - manifests-repo
    related_skills:
      - manifests-change
      - overlay-authoring
      - secrets-authoring
      - resource-authoring
      - workload-migration
platforms:
  - linux
  - macos
  - windows
---

# Shikanime Manifest Authoring

Author and edit Kubernetes manifests in `shikanime-labs/manifests`
following the repo's structure: one kind per file, sorted `resources:`
lists, the base/overlay split, and the repo's labeling, probe, storage,
and netpol discipline. This file holds the short actionable rules; the
deep dives live in `references/` behind explicit load pointers.

## When to Use

- Adding or editing a workload, Service, route, PVC, VPA, netpol,
  HelmRelease, namespace, or kustomization in `shikanime-labs/manifests`.
- Deciding where a new resource lives: `apps/`, `clusters/`,
  `infrastructure/` or `configs/`.
- Choosing between a base file, an overlay patch, a component, or a new
  tree.
- Verifying a tree builds before shipping.

Don't use for sops-encrypted secret files — that is
`secrets-authoring`. Don't use for commit style — that is
`sks-commit`. New here? Start with `manifests-change`.

## Load Pointers

- Read `references/repo-map.md` when deciding which tree a resource
  belongs to, or when touching `infrastructure/` or `configs/`.
- Read `references/app-shapes.md` when creating a new app tree or
  matching an existing app's base layout, or when writing a base
  `kustomization.yaml`.
- Read `references/overlays-and-patches.md` when writing overlay patches,
  components, or cluster-flavor overlays.
- Read `references/networking.md` when touching HTTPRoutes, tailnet
  hostnames, or NetworkPolicies.
- Read `references/storage-and-pvc.md` when adding or patching PVCs or
  `volumeClaimTemplates`.

## Core Rules

- One kind per file, named by the short kube resource name
  (`sts.yaml`, `deploy.yaml`, `svc.yaml`, `httproute.yaml`,
  `netpol.yaml`, `vpa.yaml`, `pvc.yaml`, `hr.yaml`, `ns.yaml`,
  `helmrepo.yaml`, `vmrule.yaml`, …). The inference apps are the one
  documented exception (several Envoy AI Gateway CRDs describe one
  model endpoint).
- `kustomization.yaml` `resources:` lists and Flux `dependsOn` lists are
  written sorted. Several resources of one kind are separate documents in
  one file. References between objects go by name: name every port, and
  refer to the name.
- Do not restate what the cluster adds to every pod. Security defaults and
  the size of an unset `emptyDir` come from
  `configs/default/base/mutatingadmissionpolicy.yaml`. An app that needs
  another value sets it itself, and its name goes in the matching check of
  `configs/gatekeeper/base/constraints.yaml`.
- Use a Deployment unless the app needs its own volume. A pod that must not
  run twice gets `replicas: 1` and `strategy: Recreate`.
- Base is flavor-agnostic: transforms every cluster shares go in base;
  per-cluster or per-flavor deltas go in the overlay that owns that
  flavor.
- Workloads carry the two-key `app.kubernetes.io` label set
  (`instance`, `name`) in base, on selector, pod template, and the
  matching Service selector. Tailnet overlays carry the five-key set
  (`component`, `instance`, `name`, `part-of`, `version`) on resource
  metadata only, without `includeTemplates`: Flux's renderer also stamps
  that flag onto pod templates and `volumeClaimTemplates`, which are
  immutable on a live StatefulSet. Keep `version` synced to the base
  image tag — bump it in the same PR as any `newTag` change. Plain
  `nishir` overlays are label-free by pattern.
- Probes dial the container port by name (`tcpSocket.port: http`), never
  a secondary-CNI or macvlan address — kubelet dials probes from the
  node network namespace and a host address restart-loops a healthy
  pod. Named ports also appear as the Service `targetPort`.
- PVCs and `volumeClaimTemplates` carry their `storageClassName` in
  base; overlays never patch the class. Sizes grow to the next power of
  two above measured live usage (`df`/`du`), never speculative
  multiples.
- Hostname split is strict: `overlays/<cluster>/` carries
  `*.i.shikanime.studio` ONLY; `overlays/<cluster>-tailnet/` carries
  `*.taila659a.ts.net` ONLY. Never duplicate a hostname across both.
- Base netpols keep transport-agnostic rules only (default-deny ingress
  unless an intra-app flow exists); exposure rules are appended by the
  overlay that owns the exposure path.
- Config files live in a subfolder named after the ConfigMap that
  `configMapGenerator` makes from them (e.g. `kubernetes-mcp/config.toml`).
- Secrets: SOPS encrypts only selected fields via per-app
  `encrypted_regex` rules defined in `flake.nix`; the rest of the file
  stays plaintext. Encrypted files use the `*.enc.*` naming pattern and
  live in a subfolder named after the secret (e.g.
  `discord-webhook/.enc.env`), wired into Flux `secretGenerator` entries
  by the cluster overlay. Decrypted outputs are derived by stripping
  `.enc.` — never commit them; change the encrypted source instead.
  How to edit them: `secrets-authoring`.

## Don't Add (YAGNI)

- A second kustomization layer that only re-lists the same resources.
- A ConfigMap/Secret duplicating what the app already reads from env or
  a mounted secret.
- A VPA in a tree that already has `vpa.yaml`.
- A probe on a macvlan/br1 host address.
- A label on base that belongs in an overlay.
- A new abstraction (shared base, common component, helper
  kustomization) when the existing per-app tree already covers the case.
  A pattern that exists three times in the repo is the pattern; a fourth
  copy is normal.
- An overlay for a cluster flavor that no app uses yet.

## Generic Mechanics Live In The Catalog

- Kustomize v5 patch semantics (single-doc JSON6902 patch files,
  add-as-replace, list-append behavior, strategic-merge vs JSON6902
  routing, VCT list replacement) and Flux reconcile mechanics:
  `sks-edit` `references/kubernetes-manifests.md`.
- sops envelope mechanics (decrypt-edit-encrypt, recipients, store
  formats): `sks-edit` `references/sops-secrets.md`.

## Verification

```bash
# kustomize builds the tree you touched
kustomize build clusters/<cluster>/overlays/<overlay>
kustomize build apps/<app>/overlays/<cluster>

# resources list is sorted
grep '^  - ' apps/<app>/base/kustomization.yaml

# one kind per file, named by short resource name
ls apps/<app>/base/ | grep -E '\.yaml$'

# probes target a named container port, not a host address
grep -A3 'livenessProbe\|readinessProbe' apps/<app>/base/sts.yaml

# tailnet hostnames appended with scalar add, not list replace
grep -E 'op: (add|replace)' apps/<app>/overlays/*-tailnet/*.yaml

# staged diff is only the yaml you intended
git diff --stat origin/main
```

## Pitfalls

- **Read rendered output, not source.** `kustomize build` is the
  verification; a partial overlay patch can look fine in the base file
  while silently dropping fields in the composed tree.
- **VCT list entries are replaced, not merged.** An overlay patch must
  restate the whole entry; a partial patch drops fields silently.
- **A live object with no manifest in this repo is drift.** Never build
  on it, and ask before deleting it. Flux reverts a live `kubectl patch` at
  the next reconcile (suspend the Kustomization only for interim relief).
- **One overlay building is not the composited tree building.** Verify
  the build entrypoint
  (`clusters/<cluster>/overlays/<overlay>/kustomization.yaml`) when the
  change reaches the composed tree.

## See Also

- `sks-commit` — commit style for manifests: plain-text capitalized
  title, no conventional prefix, `Signed-off-by:` +
  `Co-authored-by: Automata` trailers, `gitlint` CC1 enforces
  `Signed-off-by`.
- `sks-dev` — worktree, branch, push and landing.
- `secrets-authoring` — edit the `*.enc.*` secret files this
  manifest references.
- `sks-review` — reviewer lens that enforces YAGNI and the repo
  conventions on the PR.
