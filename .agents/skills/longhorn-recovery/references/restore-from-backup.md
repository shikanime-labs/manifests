# Restore a Longhorn Volume from Its Backup

For a volume that is gone, or whose data is wrong. When the volume exists and
only refuses to mount, repair it first (`xfs-recovery.md`): a backup is up to a
day older.

Databases are not restored this way. See `database-recovery`.

## Before

1. Look for something newer than the backup: a second replica, or a snapshot on
   the volume. A snapshot goes back in place and takes seconds.

2. Ask for a yes that names the volume, the age of the backup and what is lost.

3. Choose the backup. It must be `Completed`:

   ```bash
   kubectl -n longhorn-system get backups.longhorn.io \
     --sort-by=.status.backupCreatedAt -o custom-columns=\
   NAME:.metadata.name,VOLUME:.status.volumeName,\
   STATE:.status.state,CREATED:.status.backupCreatedAt | grep <volume>
   kubectl -n longhorn-system get backups.longhorn.io <backup> \
     -o jsonpath='{.status.url}{"\n"}{.status.volumeSize}{"\n"}'
   ```

   The address holds the name of the bucket. Do not copy it into a PR.

4. Look at the free room of the disks with the right tag. The copy needs the
   full size of the data.

## Restore

Use a new name beside a live or damaged volume. Use the old name only when the
old volume no longer exists, as in a rebuilt cluster: the volumes in
`configs/default/overlays/<cluster>/pv.yaml` are looked up by name.

```yaml
apiVersion: longhorn.io/v1beta2
kind: Volume
metadata:
  name: <new name>
  namespace: longhorn-system
spec:
  accessMode: <rwo or rwx, as before>
  diskSelector: [<disk tag of the class>]
  frontend: blockdev
  fromBackup: "<url>"
  numberOfReplicas: <copies of the class>
  size: "<volumeSize, in bytes, in quotes>"
```

Wait. Nothing may mount it before `restoreRequired` is `false` and the state is
`detached`:

```bash
kubectl -n longhorn-system get volumes.longhorn.io <new name> \
  -o jsonpath='{.status.restoreRequired} {.status.state}{"\n"}'
```

## Check it before the app sees it

Create a PV with `volumeHandle: <new name>`, `fsType: xfs` and
`persistentVolumeReclaimPolicy: Retain`, a claim with `volumeName`, and a
temporary pod that mounts it read-only. Look at the newest files and count them.

Then delete the pod, the claim and this PV, in that order. A PV belongs to one
claim, so the app could not use it. `Retain` keeps the Longhorn volume: read the
policy back before you delete, and check afterwards that the volume is there.

## Put it in place

For a rebuilt cluster, use the next section instead.

1. Find every pod that uses the claim. Some are shared, such as `archives-data`:

   ```bash
   kubectl -n <namespace> get pods -o json | jq -r '.items[]
     | select(.spec.volumes[]?.persistentVolumeClaim.claimName == "<claim>")
     | .metadata.name'
   ```

   Suspend the Kustomization of each of these apps and scale them to 0. The
   claim can't go while one pod holds it.

2. The claim must have the name that the app asks for. For a StatefulSet that is
   `<template>-<app>-<number>`, such as `config-sonarr-0`.

3. Set the old PV to `Retain` and read it back. Then swap, depending on where the
   PV comes from:

   - Made by the storage class: delete the old claim. Create a new PV with
     `volumeHandle: <new name>` and `Retain`, and the claim with `volumeName` set
     to it.
   - Declared in `configs/default/overlays/<cluster>/pv.yaml`: the volume of a PV
     can't be changed, so it needs a new PV. Suspend `config-default`. In Git,
     give the PV a new `metadata.name` and the new `volumeHandle`, and set the
     same `volumeName` in `pvc.yaml`. Delete the old claim, merge, and resume
     `config-default`. It removes the old PV object, and `Retain` keeps the old
     volume.

4. Check that the claim is `Bound` to the new PV. Start the apps and check their
   data.

5. Add the volume to the backup groups of its class. A restored volume has none,
   so it would never be backed up again:

   ```bash
   kubectl -n longhorn-system label volumes.longhorn.io <new name> \
     recurring-job-group.longhorn.io/default=enabled \
     recurring-job-group.longhorn.io/<group>=enabled
   ```

6. Keep the old volume until the maintainer says that it can go.

## In a rebuilt cluster

The apps are held, so there is no app, no old claim and nothing to swap. Restore
under the old name, check it as above, and start nothing here:
`disaster-recovery` releases the apps later.

- Declared in `configs/default`: the PV and the claim are there already and find
  the volume by its name. Check that the claim is `Bound`.
- Claims of a StatefulSet: create the namespace's claim before the app exists,
  with the exact name `<template>-<app>-<number>`, the class, size and access
  mode of the template, and `volumeName` set to a new PV with
  `volumeHandle: <old name>` and `Retain`. The StatefulSet takes a claim that is
  there and makes no new one.
- Claims that an app declares in Git: put `volumeName` in Git and create the PV
  before the app is released.

Then add the backup groups, as in step 5 above.

## Verification

The volume is `healthy`, its labels show the groups of its class, the app shows
old data, and the next backup of the new volume finishes.
