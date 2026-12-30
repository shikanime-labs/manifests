# Storage And PVCs

PVC and `volumeClaimTemplates` authoring in this repo. Read this file
when adding or patching a PVC, a VCT, or a storage-class reference.

## Class And Sizing Rules

PVCs and volumeClaimTemplates carry their `storageClassName` directly
in base — overlays never patch the class. Observed (maintainerr `sts.yaml`
volumeClaimTemplates):

```yaml
volumeClaimTemplates:
  - metadata:
      name: config
    spec:
      resources:
        requests:
          storage: 1Gi
      storageClassName: longhorn-standard
      volumeMode: Filesystem
      accessModes:
        - ReadWriteOncePod
```

Sizes grow to the next power of two above measured live usage, never
speculative multiples. Verify with `df`/`du` in-cluster before sizing an
expansion.

Which class to use, and how to grow or move a live volume:
`storage-authoring`.

## Patch Semantics

Kustomize replaces VCT list entries: an overlay patch on
`volumeClaimTemplates` must restate every field; it does not field-merge
with base. A partial overlay patch silently drops fields. Verify with
`kustomize build`, not the base file.

## Shared Claims

Standalone `pvc.yaml` (not inside a VCT) covers claims shared across
workloads (e.g. a syncthing shared data RWX claim under
`configs/default/overlays/<cluster>/`).
