---
name: disaster-recovery
description: Use when the cluster, several services or their data are gone, when rebuilding a cluster from Git, or when planning or running a restore test here.
version: 0.1.0
author: Automata
license: Apache-2.0
platforms: [linux, macos]
metadata:
  hermes:
    tags: [recovery, continuity, backup, flux, rebuild, nishir]
    related_skills:
      - database-recovery
      - longhorn-recovery
      - flux-ks-recovery
      - storage-authoring
---

# Disaster Recovery

The targets, the scenarios and the order for people are on
<https://docs.shikanime.studio/infrastructure/continuity>. This skill is how to
do it in this repository. Reading is always allowed. Everything that restores,
resets, deletes, restarts or switches over needs a clear yes first.

The rebuild below was checked by rendering the manifests, not by losing a
cluster. Check each step before you go on, and correct this skill when it is
wrong.

## Find the skill

Take the lowest layer that is broken. What is wrong above it is a consequence.

| What is broken | Load |
| --- | --- |
| A machine, or the control plane | `node-recovery`, in the `machines` repository |
| Flux applies nothing, or one app is stuck | `flux-ks-recovery` |
| A volume does not mount, a disk is fenced | `longhorn-recovery` |
| A volume is gone, or its data is wrong | `longhorn-recovery`, `references/restore-from-backup.md` |
| A Postgres is gone, or its data is wrong | `database-recovery` |
| Pods are stuck after a network cut | `partition-zombie-recovery` |
| Certificates are refused everywhere | `cert-ca-rotation-recovery` |
| A bad merge, with the data intact | revert the commit |
| All of it | this skill, Rebuild a cluster |

## Look first

```bash
kubectl get nodes -o wide
flux get kustomizations -A | grep -v True
kubectl -n longhorn-system get volumes.longhorn.io | grep -vE 'healthy|detached'
kubectl -n longhorn-system get backups.longhorn.io | grep -i progress
kubectl get clusters.postgresql.cnpg.io -A
```

Report, before you propose a step: what still works, what is lost, the age of
the last good copy, and the way that loses the least. Prefer them in this
order: wait for a node, a second copy, a snapshot, a backup.

Then stop what makes it worse, after asking:

- An app that writes to damaged data: suspend its Kustomization and scale it to
  0.
- A backup job that is about to expire the last good backup: remove the group
  from that volume.

## The order

1. Storage, certificates and Flux: `infrastructure-*`, then `config-*`
2. Databases: `apps-postgres-*`
3. Volumes of the apps
4. Access: `lldap`, `authelia`, `vaultwarden`, `blocky`
5. People: `immich`, `forgejo`, `synapse` and its bridges, `syncthing`,
   `copyparty`
6. Tools: `hermes-agent`, `honcho`, `inference` and the models, `grafana`
7. What is found again and not restored: films, series, music, metrics, logs

## Rebuild a cluster

Flux starts every app as soon as it can. On a new cluster it would start them on
empty volumes and new databases. A Matrix bridge then registers as a new device,
and new data has to be merged with the old. So hold the apps first.

1. Check that you have what Git does not give: the key that opens the encrypted
   files, and the access to the backups. Without them, stop.

2. Before the first server starts, add this to
   `clusters/<cluster>/overlays/<overlay>/kustomization.yaml` and merge it:

   ```yaml
   patches:
     - patch: |-
         - op: add
           path: /spec/suspend
           value: true
       target:
         group: kustomize.toolkit.fluxcd.io
         kind: Kustomization
         name: apps-.*
   ```

   Check it. Both numbers must be the same:

   ```bash
   kustomize build clusters/<cluster>/overlays/<overlay> >/tmp/ks.yaml
   grep -c '^  name: apps-' /tmp/ks.yaml
   yq -N 'select(.spec.suspend == true) | .metadata.name' /tmp/ks.yaml \
     | grep -c '^apps-'
   ```

3. Install the machines and start the control plane: `node-recovery` in
   `machines`. The servers bring Flux and its key.

4. Wait until every `infrastructure-*` and `config-*` is `Ready`, except those
   that Git suspends on purpose and those that depend on a held app, such as
   `config-grafana-operator`. `flux get kustomizations -A` names the missing
   dependency.

5. Wait until Longhorn lists the old backups:

   ```bash
   kubectl -n longhorn-system get backuptargets.longhorn.io
   kubectl -n longhorn-system get backupvolumes.longhorn.io
   ```

6. Bring the databases back per `database-recovery`, Replace a lost database.
   Release a database only in the merge that carries its recovery settings, or
   it starts empty. Its app stays held. To release, add a second patch below the
   first one, and make its list longer with each merge:

   ```yaml
     - patch: |-
         - op: replace
           path: /spec/suspend
           value: false
       target:
         group: kustomize.toolkit.fluxcd.io
         kind: Kustomization
         name: apps-postgres-(lldap|authelia)
   ```

   `flux resume` alone does not last: `flux-system` sets the suspension again.

7. Bring the volumes back per `longhorn-recovery`,
   `references/restore-from-backup.md`, with its section for a rebuilt cluster,
   in the order above. Small ones first. A large library can go on for days and
   must not hold up the rest.

8. Release the apps the same way, in the order above, one group for each merge.
   Release an app only when its database and its volumes are back.

9. After each group, check that the data is the old data, not a new and empty
   app. Only then go on.

10. Remove both patches. Check that new backups finish.

## Run a restore test

1. Ask for a yes that names the service, the time and what stops.
2. Restore beside the live copy, under a new name. Never reuse a live name.
3. Keep the copy harmless: no writes to the live backup path, no route, and no
   start of an app that signs in elsewhere, such as a bridge.
4. Measure the time and the age of the newest data. Compare counts of rows or
   files.
5. Remove only what the test created. List it first.
6. Report the two numbers next to the targets, and correct what was wrong in the
   skill. Do not write weak spots into this public repository.

## Pitfalls

- **A restored cluster state is older than the disks.** Longhorn's records come
  back as they were, while the volumes went on. Check every volume before an app
  starts, and delete no replica that looks unknown.
- **A second cluster with the live settings is dangerous.** It uses the same
  buckets, names and accounts. Cut it off from the network, or change them
  first.
- **Sign-in needs its database, and other apps need sign-in.** Do not debug an
  app's login before `authelia` and `lldap` are back.
- **A machine that asks a service of the cluster for names or packages** can't
  start before the cluster does. Point it elsewhere for the time.
- **Metrics start empty.** An alert that is silent proves nothing after a
  rebuild.

## Verification

Every Kustomization is `Ready` except those suspended on purpose, no volume is
degraded, each database has its second copy, one app of each group shows old
data after a real sign-in, and a new backup of each kind has finished.
