---
name: database-authoring
description: Use when adding, moving, resizing or deleting a Postgres (CloudNativePG) or Valkey (Hyperspike) database for an app in this repo.
version: 0.1.0
author: Automata
license: Apache-2.0
platforms: [linux, macos]
metadata:
  hermes:
    tags: [postgres, cnpg, valkey, hyperspike, database, nishir]
    related_skills:
      - secrets-authoring
      - storage-authoring
      - workload-migration
---

# Databases

For a lost or damaged Postgres, stop and load `database-recovery`. It does not
cover Valkey: a Valkey here lives in an `emptyDir`, so a new pod starts empty
and there is nothing to restore.

Each app has its own database, in its own app directory. Copy an existing one.
Never write one from memory.

| Need | Copy | Operator |
| --- | --- | --- |
| Postgres | `apps/metatube-postgres` and `apps/metatube/components/postgres` | CloudNativePG |
| Valkey | `apps/immich-valkey` and how `apps/immich` connects | Hyperspike |

Postgres databases live in `shikanime-postgres`. Valkeys live in the
`-valkey` namespace of their app's usage. Databases can move, so read the
namespace before you write an address:

```bash
kustomize build apps/<app>-postgres/overlays/nishir | grep -m1 namespace:
```

## Add a Postgres

1. Copy `apps/metatube-postgres` to `apps/<app>-postgres` and replace the name
   everywhere, in file contents and in directory names.

2. Keep these values as they are. Each one is there for a reason:

   | Setting | Reason |
   | --- | --- |
   | `instances: 2`, required anti-affinity | One node can stop |
   | `storageClass: longhorn-scratch` | Postgres copies the data itself |
   | `synchronous.dataDurability: preferred` | Writes go on when the standby is gone |
   | `replicationSlots.highAvailability: false` | A lost standby can't fill the disk |
   | `clientcert=verify-full` in `pg_hba` | Password and certificate are both needed |
   | `imageName` with a digest | Same version for every database |

3. Make the password from letters and digits only. Apps put it in a URL, and
   other characters break it. Example: `openssl rand -hex 32`.

4. Create the login Secret twice with the same content: one in
   `apps/<app>-postgres/overlays/nishir/<app>-postgres-app/.enc.env`, one in
   `apps/<app>/overlays/nishir/<app>-postgres-app/.enc.env`. A pod reads only
   Secrets of its own namespace.

5. In the app, add `components/postgres`: the certificate mount, `PGSSLCERT`,
   `PGSSLKEY`, and the address
   `<app>-rw.<database namespace>.svc.cluster.local`. The overlay adds the
   client `Certificate` and `PGSSLROOTCERT`.

6. In `netpol.yaml` of the database, name the namespace and the pod labels of
   the app.

7. In `ks.yaml`, add `apps-postgres-<app>` with a `Cluster` health check. Add
   it to the app's sorted `dependsOn`. An app depends on its own database, and
   on another app when it calls that app, never on that app's database.

8. Do not add a VPA to the database.

## Add a Valkey

Copy `apps/immich-valkey`. Keep `standalone: true`, `replicas: 1`, the password
Secret `<app>-valkey`, the `emptyDir` with its size limit, and the client list
in `networkPolicy`. The password lives in two Secrets, one per namespace:
change both together.

The operator refuses a change of the volume settings on a live `Valkey`. The
object must be deleted once and recreated by Flux. Ask first: the data is lost
when both pods go at once.

## Move an app from SQLite to Postgres

Ask before starting. The app stops during the move.

1. Merge the empty database first. Check that it is healthy.
2. Let the app create its tables in a test database, then rehearse the copy
   with an online copy of the data.
3. Check that no volume is rebuilding and no backup is running.
4. `flux suspend kustomization apps-<app>`, then merge the switch.
5. Scale the app to 0. Take a snapshot. Copy the data. Compare the row count of
   every table.
6. Resume only after the counts match:
   `flux resume kustomization apps-<app>`.
7. Keep the old file and the snapshot until the maintainer says to delete them.

## Check a Postgres

```bash
kubectl -n <namespace> get cluster <app>
kubectl -n <namespace> exec <primary pod> -c postgres -- psql -c \
  "select application_name, state, sync_state from pg_stat_replication"
kubectl -n <namespace> exec <primary pod> -c postgres -- psql -c \
  "select pid, wait_event, left(query, 60) from pg_stat_activity
   where wait_event = 'SyncRep'"
```

A healthy cluster shows one `streaming` row and no `SyncRep` row. The status of
the `Cluster` can be green while writes are stuck: always read both.

## Pitfalls

- **Deleting a `Cluster` deletes its volume claims.** Only a restore from the
  bucket brings the data back. Never delete one to fix it.
- **Never run two copies of an app on one database** unless the app supports
  it. A Matrix bridge must also never start on an empty database: it would
  register as a new device.
- **A cordon moves the primary.** CloudNativePG hands over to the standby when
  the node is cordoned. Expect a short break.
- **Two instances need two nodes** that match the storage tag. Check before
  adding a node selector.
- **A restore needs a volume larger than the data** and a new `serverName` for
  its backups. Two clusters must never write to one backup path.
- **Backups run one after the other.** Give a new `ScheduledBackup` the usual
  schedule, and do not start several by hand together.

## Verification

Both directories build, both Secrets hold the same password (compare hashes,
never print them), the standby streams, and the app answers.
