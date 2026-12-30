---
name: database-recovery
description: Use when a Postgres (CloudNativePG) database here is lost, damaged or holds wrong data, or must go back to an earlier time, or to test its backup.
version: 0.1.0
author: Automata
license: Apache-2.0
platforms: [linux, macos]
metadata:
  hermes:
    tags: [postgres, cnpg, barman, restore, recovery, nishir]
    related_skills:
      - database-authoring
      - disaster-recovery
      - longhorn-recovery
---

# Database Recovery

Each database sends every change and a daily backup to a bucket, kept for 30
days. A restore always makes a new `Cluster`. It never repairs one in place.

## Choose the way

| What you see | Do |
| --- | --- |
| The primary's node is gone | nothing: the standby takes over. Check it |
| One instance is damaged or full, the other is healthy | delete the bad pod and its claim. The operator makes a new copy |
| Both are gone | restore the latest state |
| Data was deleted or changed by mistake | restore to a time before it, beside the live one |

Before you delete an instance, prove that the other one is the primary and
answers: `kubectl -n <namespace> get cluster <app> -o yaml`, then a real query.
The status can be green while a copy is stuck.

**Never delete a `Cluster` to fix it.** Its claims go with it. The one exception
is Replace a lost database, when no instance is left.

## Read the names first

Both ways below need them. Do not guess them from the name of the app:

- The directory: `spec.path` of the Kustomization `apps-postgres-<app>`, without
  `overlays/<cluster>`. Some are nested, such as `apps/servarr/radarr-postgres`.
  It is `<dir>` below.
- The backup path in use: `serverName` under `plugins` in the live `Cluster`, or
  in `<dir>/base/cluster.yaml` when it is gone. When it is not set, it is the
  name of the `Cluster`. It is `<server>` below. After an earlier restore it
  differs from `<app>`, and `<app>` then holds only old backups.

## Restore beside the live one

This works for a test and for a deletion by mistake. Ask first.

1. Read the live settings, and find a time that a backup covers:

   ```bash
   kubectl -n <namespace> get cluster <app> -o yaml >/tmp/<app>.yaml
   kubectl -n <namespace> get backups.postgresql.cnpg.io | grep <app>
   ```

2. Write a new `Cluster` from `<dir>/base/cluster.yaml`, with the same image,
   `postgresql.parameters` and locale, and these differences:

   ```yaml
   metadata:
     name: <app>-restore
   spec:
     instances: 1
     storage:
       size: <at least twice the live size, and 4Gi or more>
       storageClass: longhorn-scratch
     bootstrap:
       recovery:
         source: origin
         # Only to go back in time. Always with the time zone.
         recoveryTarget:
           targetTime: "2026-01-31T08:00:00+00:00"
     externalClusters:
       - name: origin
         plugin:
           name: barman-cloud.cloudnative-pg.io
           parameters:
             barmanObjectName: cnpg-backups
             serverName: <server>
   ```

   Leave out `plugins`, `certificates`, `managed` and `bootstrap.initdb`.
   Without `plugins` the copy can't write to the live backups.

   Network policies here select a database by its name, so add a copy of
   `<dir>/base/netpol.yaml` for `<app>-restore`, without the rule that lets the
   app in. The operator must reach the new pod.

3. Apply it by hand in the namespace of the live one. Git does not need a copy
   that lives for an hour.

4. Wait for `Cluster in healthy state`, then compare with the live one: the list
   of tables, the row count of the important ones, and the newest entry.

5. Put back only what the mistake touched. Ask again, with the list of rows,
   before you write to the live database:

   - Deleted rows: insert the rows whose key is missing in the live table.
   - Changed rows: export the table from both, compare by primary key, and list
     each row that differs with both values. A difference can also be a valid
     change made since. Let the maintainer choose the rows. Save their live
     values, then update them by key in one transaction, and only where the live
     value is still the one on the list.

6. Clean up. The class keeps volumes, so deleting the copy is not enough. Write
   the names down first, because the PV is gone before the last step:

   ```bash
   kubectl get pv -o custom-columns=\
   PV:.metadata.name,CLAIM:.spec.claimRef.name,\
   NS:.spec.claimRef.namespace,VOLUME:.spec.csi.volumeHandle \
     | grep -E ' <app>-restore-[0-9]+ '
   ```

   Show the list and ask. Then delete `<app>-restore`, the PV on the list, and
   the Longhorn volume in its `VOLUME` column, in that order. Delete nothing
   that is not on the list.

## Replace a lost database

The app stays stopped until the end. Ask first, and name what is lost.

1. Suspend `apps-<app>` and `apps-postgres-<app>`, and scale the app to 0.

2. Keep what is left of the old volumes. They are set to `Retain`: note their
   names, and delete none.

3. If the `Cluster` object still exists, it has to go: `bootstrap` counts only
   when a `Cluster` is created. Check that no instance can be saved and that
   every PV of its claims prints `Retain`. Ask for a yes to this deletion by
   name, then delete the `Cluster` and wait until its claims are gone. The new
   one gets new claims and volumes, and the old volumes stay.

4. In `<dir>/base/cluster.yaml`, replace `bootstrap.initdb` with
   `bootstrap.recovery` as above. Keep `database`, `owner` and `secret` there.
   In `namereference.yaml` of the overlay, change the path to
   `spec/bootstrap/recovery/secret/name`, or the login is not found.

5. Give the new one its own backup path: under `plugins`, add
   `serverName: <app>-<date>` next to `barmanObjectName`. The old path stays as
   it is, and the source keeps `serverName: <server>`.

6. Raise `storage.size` when the log to replay is larger than the free room.

7. Merge, resume `apps-postgres-<app>` (in a rebuild: release it, see
   `disaster-recovery`), and wait until both instances run. Start
   an extra backup, and check that it finishes.

8. Check the data. Then resume `apps-<app>`. In a rebuild it stays held until its
   volumes are back.

`bootstrap` counts only when a `Cluster` is created, so it can stay as it is
afterwards. The new `serverName` has to stay.

## Pitfalls

- **The volume fills up while the log is replayed.** A small database can need
  several times its live size. The pod then stops with a full disk: start again
  with a larger volume.
- **"Expected empty archive"** means that the new `Cluster` writes to a path that
  already holds backups. Change `serverName`. Never turn that check off.
- **A target time after the last change fails.** Leave `recoveryTarget` out to
  get the latest state.
- **The passwords are not in the backup.** They are in the encrypted files here.
- **Never start a Matrix bridge on an empty database,** and never run it twice:
  not even for a test.
- **Restore one after the other.** Several at once fill the line and the disks.

## Verification

Both instances run on two nodes, `pg_stat_replication` shows `streaming`, a new
backup finished under the new path, and the app shows data that a person
recognizes.
