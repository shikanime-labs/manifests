# Overlays And Patches

Overlay structure and patch placement in this repo. Read this file when
writing overlay patches, components, or cluster-flavor overlays.

## Overlay Inheritance

`overlays/<cluster>-<overlay>/` (e.g. `nishir-tailnet`) builds on
`resources: - ../<cluster>` — cluster-wide transforms set in
`overlays/<cluster>/` apply to every overlay flavor of that cluster.
Transforms needed on all clusters belong in base; transforms only for
one flavor go in that flavor's overlay.

## Patch Placement

Every patch to a core kube resource (StatefulSet, Deployment, Service,
…) is a strategic-merge file `patch-<resource>.yaml` listed under
`patches:`. JSON6902 inline entries (`patch: |-` + `target:`) are for
CRDs and specific cases the strategic merge cannot express: list appends
like `env/-`, keyed lists without merge keys, and hostname appends.

## Kustomize v5 Semantics

The generic patch semantics — JSON6902 patch files are single ops-list
docs, `add` on an existing member acts as replace (RFC 6902), list
`add` appends, VCT list entries are replaced not merged — are owned by
the catalog skill `sks-edit`,
`references/kubernetes-manifests.md`; load it before writing non-trivial
patches. The repo-specific consequences:

- Tailnet overlays append hostnames with a JSON6902 `op: add` on
  `/spec/hostnames/-` with a scalar `value:`. Never pass a list value
  (that appends a nested list) and never use `op: replace` on
  `/spec/hostnames` in tailnet overlays.
- A component that references a named probe port must declare that
  `containerPort` in the same patch tree.
- An overlay patch on `volumeClaimTemplates` must restate every field;
  a partial patch silently drops fields. Verify with `kustomize build`,
  not the base file.
