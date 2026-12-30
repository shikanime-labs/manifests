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
     --sort-by=.status.backupCreatedAt | grep <volume>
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

## Put it in place

1. Suspend the app's Kustomization and scale it to 0.

2. The claim must have the name that the app asks for. For a StatefulSet that is
   `<template>-<app>-<number>`, such as `config-sonarr-0`.

3. Set the old PV to `Retain` and read it back, delete the old claim, then create
   the claim with `volumeName`. See `storage-authoring`, Move a claim to another
   namespace.

4. Start the app and check its data.

5. Add the volume to the backup groups of its class. A restored volume has none,
   so it would never be backed up again:

   ```bash
   kubectl -n longhorn-system label volumes.longhorn.io <new name> \
     recurring-job-group.longhorn.io/default=enabled \
     recurring-job-group.longhorn.io/<group>=enabled
   ```

6. Keep the old volume until the maintainer says that it can go.

## Verification

The volume is `healthy`, its labels show the groups of its class, the app shows
old data, and the next backup of the new volume finishes.
