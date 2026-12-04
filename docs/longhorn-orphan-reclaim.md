# Orphaned Longhorn storage — detection and reclaim

Longhorn's `Retain` reclaim policy keeps a volume (and its capacity)
allocated forever after its PVC is deleted, and detached volumes with no
PV referencing them are invisible to kubectl entirely. This runbook covers
both orphan classes on nishir.

## Detection

Two alerts in `configs/victoria-metrics/overlays/nishir/vmrule.yaml`:

- `LonghornVolumeDetachedStale` — `longhorn_volume_state{state="detached"} == 1`
  for 7d. Catches PV-less orphans (`synapse-data` class) that sit detached
  and invisible to kubectl.
- `LonghornReleasedPV` —
  `kube_persistentvolume_status_phase{phase="Released"} == 1`
  for 24h. Catches the Retain-policy class: claim deleted, volume
  retained.

## Triage

For each alerted volume, establish its class before touching anything:

```sh
# who references the volume? (empty output = true orphan)
kubectl get pv -o json | jq -r '.items[]
  | select(.spec.claimRef.name == "<pvc>") | .metadata.name'
```

- Released PV + deleted PVC whose workload is retired → reclaim candidate.
- Detached Longhorn volume with NO PV `volumeHandle` pointing at it →
  true orphan, reclaim candidate.
- Detached volume that a PV still references → check whether the
  workload is scaled to zero (scale it back) or retired (reclaim
  candidate).

Check the issue tracker for a keep rationale before assuming orphan:
kept volumes are listed on their tracking issue with a reason line.

## Reclaim (snapshot first)

1. Snapshot the volume (Longhorn UI or `longhornctl`): a reclaim is
   irreversible once the snapshot is deleted, so the snapshot is the
   only undo.
2. Delete the Longhorn volume (`kubectl -n longhorn-system delete
   longhorn volume <name>` via the CR, or the UI). For Released PVs,
   delete the PV object first; the backing volume then becomes
   detached and follows the same path.
3. Verify the capacity returned: `longhorn_disk_usage_bytes` drops and
   the node's `NodeFilesystemAlmostOutOfSpace` pressure eases.

## Known keep-list

(record kept volumes here with a rationale line; keep-listed volumes
are expected fire for the alerts and should be silenced, not reclaimed)

- (none yet — the six candidates on issue #3145 await the operator's
  disposition: pvc-89fc1ce2, pvc-c1931407, pvc-f227eede, synapse-data,
  pvc-220d8b07/automata-workspaces, pvc-53dbd66e/home-dsh-0)
