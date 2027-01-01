---
name: overlay-authoring
description: Use when authoring or editing kustomization overlays, apps, or components in this repo.
version: 0.2.0
author: Shikanime Deva, Hermes Agent
license: Apache-2.0
platforms: [linux, macos]
metadata:
  hermes:
    tags: [kustomize, kubernetes, gitops, overlays, nishir]
    related_skills: [manifests-change, flux-ks-recovery, workload-migration]
---

# Overlay Authoring

AGENTS.md owns the layout and overlay conventions; this skill owns the
failure modes that bite while applying them. Read AGENTS.md first — everything
below assumes it.

## When to Use

- Adding a new app (base + overlays + `ks.yaml` wiring).
- Editing any `apps/`, `infrastructure/`, `configs/`, or `clusters/`
  kustomization or its patches.
- Diagnosing "rendered fine locally, CI red" or "merged, nothing deployed".

## Render the deploy path, not the overlay name

A Flux Kustomization's `spec.path` frequently points at the `-tailnet`
aggregate while the KS name mirrors the plain overlay:

```bash
kubectl -n flux-system get kustomization <ks> \
  -o jsonpath='{.spec.path}'
```

`kustomize build overlays/<plain>` passing proves nothing about the deploy
path — always render THAT path locally. Same for health checks: a
`spec.healthChecks` entry naming a `kind` the workload no longer has (common
after a Deployment→StatefulSet migration) times out every reconcile while the
real workload runs healthy. The fix lives in the owning `ks.yaml`.

## Patch Mechanics

Generic Kustomize v5 patch semantics — single-doc JSON6902 patch files,
add-as-replace, strategic-merge vs JSON6902 routing, VCT list
replacement (a partial patch silently drops fields and `kubectl
kustomize` still exits 0), the probe-port component rule — are owned by
the catalog skill `sks-edit`, `references/kubernetes-manifests.md`; load it
before writing patches. Repo-specific additions:

- Keep the name suffix hash on generated Secrets and ConfigMaps: it restarts
  the app when the content changes. When a custom resource must refer to one,
  add a `namereference.yaml` for its field. Switch the hash off only when
  kustomize can't carry the name: another Flux Kustomization uses it, a chart
  expects a fixed name, or the reference is in another namespace (a
  HelmRelease in `flux-system`). Don't add a comment about it.
- Removing `disableNameSuffixHash` from a secretGenerator changes every
  rendered generated name — check nothing references the plain name.

## Tailnet gotchas

- Hostname append is a scalar: `op: add` on `path: /spec/hostnames/-` with
  `value:`. A list value appends a nested list; `replace` on
  `/spec/hostnames` clobbers the cluster flavor. Never either.
- The five-key label set carries `version` synced to the base image tag —
  bump it in the same PR as any `newTag` change.
- A `labels:` transformer writes its pairs onto resource metadata only —
  neither pod templates nor selectors see them. Never add
  `includeTemplates`: Flux's renderer also stamps that flag onto pod
  templates and `volumeClaimTemplates`, which are immutable on a live
  StatefulSet, so the next label bump fails the apply until each
  affected StatefulSet is recreated.
- Route-less apps (headless Service, DNS-only consumers) need no
  `*-tailnet` overlay; their labels live in `overlays/<cluster>/` — the
  terminal overlay the Flux path targets.

## Netpol placement

Rules between namespaces: `exposure-authoring`.

Base keeps transport-agnostic rules only (deny-all ingress unless an
intra-app flow exists). Exposure rules are appended by inline JSON6902
entries in the overlay owning the exposure path:

- vmagent scrape grants: port NAME must equal the VMServiceScrape's target
  svc port — a policy admitting `metrics` against a scrape targeting `http`
  is a dead scrape despite looking permissive.
- Split netpol entries per peer: one `ports` list is shared across ALL
  `from` peers of an entry; mixing app peers with vmagent leaks ports.
- No VMServiceScrape ⇒ no vmagent entry at all; vestigial grants get
  deleted.
- Envoy data-plane pods reach app pods even without a netpol ingress entry,
  and `kubectl port-forward` bypasses netpol entirely — neither is proof of
  netpol correctness.

## Storage and sizing

- VPA: every app base carries `vpa.yaml`. Floors/caps decisions:
  `resource-authoring`.
- PVC/PV sizes grow to the next power of two above measured live usage —
  verify with `df`/`du` in-cluster before sizing an expansion; never
  speculative multiples.
- Storage class changes on a live claim and PVC-to-VCT conversions are
  migrations: `workload-migration`. Changes to a class or a backup job:
  `storage-authoring`.

## New app recipe

Worked pattern (each new app follows it):

1. `apps/<app>/base/` — one kind per file named
   `<short-kube-resource-name>.yaml` (`deploy.yaml`/`sts.yaml`, `svc.yaml`,
   `vpa.yaml`, `netpol.yaml`, `pvc.yaml` as needed), `resources:` sorted.
2. Components (`components/tls/`, `components/monitoring/`) — each a
   kustomize Component; the cluster overlay composes them.
3. Overlays per cluster flavor; tailnet flavors build on
   `resources: [- ../<cluster>]`.
4. Wire the Flux KS (`clusters/<cluster>/overlays/<overlay>/ks.yaml`) with
   health checks matching the REAL workload kind, and a sorted `dependsOn`:
   its own database, the apps it calls, and the operators whose objects it
   uses.
5. Choose the namespace by use: `shikanime-media`, `shikanime-automata`,
   `shikanime-forge`, `shikanime-identity`, `shikanime-chat`. Do not add an
   app to `shikanime`. When none fits, ask.
6. Add the web address per `exposure-authoring`, the database per
   `database-authoring`, the alerts per `monitoring-authoring`.
7. Render battery before shipping: every touched overlay + the cluster
   aggregate + `skaffold` profiles (`nishir-tailnet`).

## Pitfalls

### No dangling files

Every file must be referenced by its kustomization (`path:` / `files:` /
`envs:` / inline). After deleting a resource, grep the kustomization — an
unreferenced file is dead weight, and CI treefmt still formats it.

## Verification

```bash
# fleet sweep: every kustomization renders
find apps infrastructure configs clusters -name kustomization.yaml \
  -not -path '*/components/*' | while read -r k; do
    kustomize build "$(dirname "$k")" >/dev/null || echo "FAIL $k"
  done
# the tree is format-clean: a run changes only your files
nix fmt
git status --short   # restore anything outside your change-set
```

Rendered assertions worth scripting for storage/selector changes: rendered
VCT spec field-by-field, `selector` ⊆ `template.labels` per workload, zero
references to dropped names (stream-parse multi-doc YAML with
`safe_load_all`).
