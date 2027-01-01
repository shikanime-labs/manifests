---
name: storage-authoring
description: Use when adding, growing or moving a volume, picking a storage class, or changing Longhorn classes, backup jobs or settings on a healthy cluster.
version: 0.1.0
author: Automata
license: Apache-2.0
platforms: [linux, macos]
metadata:
  hermes:
    tags: [longhorn, storage, pvc, backup, nishir]
    related_skills:
      - longhorn-recovery
      - workload-migration
      - database-authoring
---

# Planned Storage Changes

For a broken volume, stop and load `longhorn-recovery`.

## Pick a class

| The data | Class |
| --- | --- |
| Settings and small app data | `longhorn-standard` |
| Large media and files | `longhorn-capacity` |
| Postgres, which copies its own data | `longhorn-scratch` |
| Can be downloaded again | `longhorn-ephemeral` |
| Short-lived, but worth one backup | `longhorn-transient` |
| Cache that refills fast | no volume: `emptyDir` with a `sizeLimit` |
| Cache that takes long to refill, such as models | `local-path` |

Read `configs/longhorn/base/storageclass.yaml` for the copies, disks and backup
groups of each class. Do not put a class in an overlay.

Every `emptyDir` sets a `sizeLimit` from measured use. Going over it evicts the
pod.

## Before touching live storage

```bash
kubectl -n longhorn-system get volumes.longhorn.io \
  -o custom-columns=NAME:.metadata.name,STATE:.status.state,HEALTH:.status.robustness
kubectl -n longhorn-system get backups.longhorn.io | grep -i progress
```

Stop when a volume you need is `degraded` or `faulted`, or when a backup runs
on it. Wait, or report. A restart during a rebuild can lose the good copy.

Take a snapshot or a backup before any change to data. Check that it finished.

## Grow a volume

1. Measure: `kubectl -n <namespace> exec <pod> -- df -h <path>`.
2. Choose the next power of two above the measured use.
3. Raise the size in Git: the PVC, or every field of the entry in
   `volumeClaimTemplates`. A StatefulSet refuses that second change, so follow
   `workload-migration`.
4. Grow the claim, never the PV first.

## Shrink a volume

A volume can't shrink. The way is a new, smaller volume and a copy:

1. Measure the use, as above. When the asked size leaves less than a third
   free, say so.
2. Check that a backup of the old volume finished today.
3. Ask for a yes that names the app, how long it stops, and the new size.
4. Declare a new claim with a new name. Never edit the size of the old one.
5. Stop the app, mount both claims in one temporary pod, and copy with
   `rsync -aHAX --numeric-ids`. Compare file counts and sizes.
6. Point the app at the new claim and start it. Check its data.
7. Keep the old claim for at least a week. Deleting it is a second question.

## Change a storage class

The parameters of a live class can't be edited, so Flux fails on the merge.
With the maintainer's yes:

1. Save it: `kubectl get storageclass <name> -o yaml > /tmp/<name>.yaml`.
2. Merge the change.
3. `kubectl delete storageclass <name>`. Volumes keep working.
4. `flux reconcile kustomization config-longhorn`.

Existing volumes keep their old values. Change those one by one if needed.

Leave `dataLocality` as it is: it is on for speed. Each class sets
`replicaAutoBalance` itself, because a strict-local volume must not be
balanced.

## Move a claim to another namespace

A claim can't change namespace. The volume can:

1. Stop the app.
2. Set the PV to Retain and read it back:
   `kubectl get pv <pv> -o jsonpath='{.spec.persistentVolumeReclaimPolicy}'`.
   It must print `Retain`. Otherwise stop.
3. Delete the old claim.
4. Replace the PV's `claimRef` with the new namespace and name, without a
   `uid`.
5. Create the new claim with `volumeName`. When Git declares the claim, Git
   must carry `volumeName` too.

## Backup jobs

`configs/longhorn/base/recurringjob.yaml` holds one job per class and period. A
volume joins jobs by group, which its class sets.

- A volume restored from a backup has no groups. Add them again.
- Jobs skip detached volumes.
- Retention counts per job name. Renaming a job leaves its old backups forever.
- Music, series and films are left out on purpose: they can be found again.

## Trims

`recurringjob.yaml` also holds one trim per class. Each trim first deletes the
newest local snapshot and those before it, also the ones made by hand, because
they hold the deleted files. It stops at a snapshot with more than one child,
which exists only after a rollback. Without one, a rollback reaches back to the
last trim at most. To keep a state for longer, make a backup.

- The next backup after a trim reads the whole volume, but uploads only blocks
  that are missing in the bucket. `capacity` and `transient` need most of a day
  for that. Keep their trims on separate days, and leave each running backup
  room to finish first. A node restart can also make a backup that long.
- Cron does not wait for a backup. Before you run a trim by hand, check that
  today's backup finished.
- `default` has no trim. A volume without the group of its class is never
  trimmed.

## Pitfalls

- **Changing the Helm values of longhorn-manager restarts it on every node.**
  Ask first, and do it when no volume rebuilds.
- **Removing a value from `defaultSettings` keeps the live setting.** Change
  the `Setting` object too.
- **USB disks reset under load.** Read them with one process, at 10 MB/s or
  less.
- **An unreadable volume can be formatted.** When a pod says that the volume
  has no filesystem and it should have one, scale the app to 0 at once.
- **Never cordon a node to place a volume.**

## Verification

The volume is `attached` and `healthy`, `df` in the pod shows the size, the app
reads its old data, and the next backup finishes.
