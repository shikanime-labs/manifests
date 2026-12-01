# Postgres major upgrades

A major-version image bump is not drop-in: PGDATA written by one major cannot
be started by the next (`database files are incompatible with server`).
authelia-postgres crashlooped exactly this way (#3528) and #3529 reverted the
bump. Major bumps to stateful postgres apps therefore never ride a renovate
auto-merge — they ride this runbook.

Scope: `apps/authelia-postgres` (postgres upstream line). `honcho-postgres`
follows the same shape; `immich-postgres` is the VectorChord line (pinned
`>=16`, #2807) and has its own upstream migration tooling.

## Preconditions (verified 2026-12-01, namespace shikanime)

- Flux kustomizations + HelmReleases all Ready, API `/readyz` ok.
- `authelia-postgres-0` Running/ready, 0 restarts, node kushira.
- PVC `data-authelia-postgres-0`: 512Mi `longhorn-standard`; data dir 133M,
  281M free. DB `authelia` 62 MB, only `plpgsql` (no extension-compat risk).
- Volume attached/healthy, 2 replicas (kushira + fushi); S3 backup target
  available (Hetzner), recurring hourly-snapshot + daily/weekly-backup jobs
  bound via the `standard`/`default` groups.
- Re-check pod health, DB size vs free space, and backup freshness at
  execution time.

## Method: logical dump → fresh cluster

Chosen over `pg_upgrade` because the 512Mi PVC fits a dump of the 62 MB
database beside the data dir, and the official images carry only their own
major's binaries. Downtime: authelia rejects logins from step 4 until step 7
(~5 min with the dump already local).

1. Confirm a rollback point. A fresh `hourly-s-*` snapshot (readyToUse) exists
   within the last hour; pin it in S3 so the rollback survives node loss:
   kubectl -n longhorn-system apply -f - (kind: Backup, snapshotName:
   <latest hourly-s snapshot>, volume: <PVC pv name>) and wait for
   status.state=Completed.
2. Dump from the old pod (still on the old major). The dump lands on the PVC
   outside PGDATA, so it survives the wipe in step 5:
   kubectl -n shikanime exec authelia-postgres-0 -- sh -c
   'pg_dumpall -h 127.0.0.1 -U "$POSTGRES_USER" > /var/lib/postgresql/dumpall.sql
   && sha256sum /var/lib/postgresql/dumpall.sql'
   Record the checksum. Confirm the file is non-empty and roughly DB-size.
3. Record pre-migration table count:
   psql -tAc "select count(*) from pg_tables where schemaname='public'"
4. Merge the image bump (kustomization.yaml `newTag` major@sha256). Flux
   applies the new pod spec on its next reconcile.
5. Stop and wipe in ONE exec so the pod never re-inits on the old data dir:
   kubectl -n shikanime exec authelia-postgres-0 -- sh -c
   'pg_ctl -D "$PGDATA" stop -m fast; rm -rf "$PGDATA"/*'
   If flux reconciled first and the pod crashloops on the old data dir, exec
   the `rm -rf "$PGDATA"/*` between restarts — that alone unblocks it.
6. The pod restarts on the new image and initdbs a fresh cluster.
7. Restore:
   kubectl -n shikanime exec authelia-postgres-0 -- sh -c
   'psql -h 127.0.0.1 -U "$POSTGRES_USER" -d postgres -f /var/lib/postgresql/dumpall.sql'
   Ignore benign errors for the postgres database itself; every app database
   and role must restore.
8. Verify: `show server_version` reports the new major, table count matches
   step 3, and authelia accepts a login.
9. Cleanup: delete `/var/lib/postgresql/dumpall.sql` once verified.
