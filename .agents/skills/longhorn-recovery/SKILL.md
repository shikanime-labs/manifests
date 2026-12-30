---
name: longhorn-recovery
description: Use when any Longhorn volume or node storage fails on the fleet.
version: 0.2.0
author: Shikanime Deva, Hermes Agent
license: Apache-2.0
platforms: [linux, macos]
metadata:
  hermes:
    tags: [kubernetes, longhorn, xfs, storage, recovery, nishir]
    related_skills: [storage-authoring, partition-zombie-recovery, nishir-nfs-recovery, disaster-recovery]
---

# Longhorn Recovery

## Before you touch anything

1. Say which volume, which node and what still works. A read is always safe.
2. When a pod says that a volume has no filesystem, or offers to format it,
   scale its app to 0 at once. The storage driver may format what it can't
   read.
3. Never delete a replica, an engine or a volume that may be the last good
   copy. Count the copies first:
   `kubectl -n longhorn-system get replicas.longhorn.io | grep <volume>`.
4. Copy the data before a repair whenever a read still works.
5. Ask before `xfs_repair -L`, before deleting any Longhorn object, and before
   rebooting a node.

Four distinct failure modes share this skill. Triage first — the recovery
levers differ and the wrong one destroys access or the API server.

## Triage

| Symptom                               | Mode            |
| ------------------------------------- | --------------- |
| Pod `ContainerCreating`, mount exit 32 | dirty XFS log   |
| + share-manager pod crash-looping     | dirty XFS (RWX) |
| Node `NotReady` / `SCHEDULABLE=False` | disk fence      |
| Volume gone, or its data is wrong     | restore         |

- dirty XFS log → `references/xfs-recovery.md`
- dirty XFS (RWX) → `references/rwx-xfs-recovery.md`
- disk fence → `references/disk-unschedulable-reboot.md`
- restore → `references/restore-from-backup.md`

Decision rule: the failure is per-volume (mount refusal) → XFS recovery;
node-wide (scheduling block) → disk-fence reboot. A bare `exit status 32` with
a healthy share-manager pod is NOT XFS — see Pitfalls before escalating.

## Procedure

1. Run the triage table against live symptoms (`kubectl get pods -A | grep -E
   'ContainerCreating|Init'`, `kubectl -n longhorn-system get nodes`).
2. Load exactly one reference, follow it end to end.
3. Verify per that reference's final section; report any gate that fails.

## Pitfalls

- Never cordon nodes to pin a volume — it broke the API server on this fleet.
  Pin via `.spec.nodeID` after the RWX→RWOP flip, never cordons.
- `xfs_repair -n` exiting **1** with "Maximum metadata LSN ... ahead of log"
  means a plain repair works; only `EXIT=2` justifies `-L`.
- Repair inside a `longhorn-manager` pod (it ships matching `xfs_repair`);
  absolute kubectl path in any backgrounded exec (host PATH is lost, exit 127).
- `Scheduled=False` / `tags not fulfilled` after repair is a storage-topology
  gap (missing disk tag, e.g. `nearline`) — fix the tag in GitOps, never drop
  replica count to hide it.
- A strict-local volume that refuses to detach with `replica should be 1 for
  strict-local volume` has an empty extra replica. Set `replicaAutoBalance:
  disabled` on the volume. Delete only the replica object that has no node, no
  disk and no `healthyAt`.
- `kubectl delete node` on a fenced node drops its Longhorn membership —
  reboot instead, and never loop reboots on a disk that stays fenced.
- ENOSPC on a PVC: expand the claim (`allowVolumeExpansion`), verify
  `status.capacity.storage` catches up, and size to the next power of two
  above measured live usage (`df`/`du`), never speculative multiples.
- VCT→hostPath (or any STS volume-structure change): the live STS dry-run
  rejects it and wedges the KS — `kubectl delete sts <name>
  --cascade=orphan`, let Flux recreate from git, then verify pods actually
  carry the NEW volume list (adopted pods outlive their old spec until
  deleted) and delete the orphaned claims explicitly.
- hostPath volumes provisioned root:root 755 → EPERM for app uids (e.g.
  65532): chown via a one-shot alpine container `runAsUser: 0` against the
  hostPath.
- An RWOP PVC "already in-use by another pod" never frees by rescheduling —
  the consumer pod must actually die first (delete it), and if the claim
  itself must go, delete pod then PVC in that order (pvc-protection).
- A PV policy patch has a silent-drop trap: the field is
  `spec.persistentVolumeReclaimPolicy` (`spec.reclaimPolicy` is unknown and
  ignored, no error). Never delete a claim after a policy patch without
  reading the policy back.

## Verification

- XFS: consumer pod `Running`, share-manager `Ready=True`, volume
  `robustness=healthy`.
- Disk fence: node `Ready`, Longhorn node `SCHEDULABLE=True`, no volume stuck
  degraded.
