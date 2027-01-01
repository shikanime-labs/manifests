---
name: manifests-change
description: Use when starting any change in this repo, before editing. Gives the steps, the checks, what to ask first, and which skill to load.
version: 0.1.0
author: Automata
license: Apache-2.0
platforms: [linux, macos]
metadata:
  hermes:
    tags: [kubernetes, gitops, workflow, safety, nishir]
    related_skills:
      - manifest-authoring
      - overlay-authoring
      - workload-migration
---

# Change This Repo Safely

A merge to `main` changes the live cluster within minutes. `release.yaml` moves
the branch `release-unstable` to it when its checks passed, and Flux applies
that branch. Follow the steps in order. Stop where a step says stop.

## 1. Find the skill or the file

| The task | Load |
| --- | --- |
| Add an app, or edit its Kubernetes objects | `manifest-authoring`, `overlay-authoring` |
| Add or edit an encrypted file | `secrets-authoring` |
| Add, move or change a Postgres or Valkey | `database-authoring` |
| Give an app a web address, open a network path, add sign-in | `exposure-authoring` |
| Change a request, a limit or a VPA | `resource-authoring` |
| Change volumes, storage classes or backup jobs | `storage-authoring` |
| Rename an app, change its kind, namespace or volume | `workload-migration` |
| Sort, rename or move files in the content volumes | `content-migration` |
| Change how a Syncthing folder syncs | `apps/syncthing/README.md` |
| Add an alert, a scrape or a dashboard | `monitoring-authoring` |
| Change models, providers or the inference gateway | `inference-authoring` |
| Tune the llama.cpp embedding server | `llama-cpp-authoring` |
| Hermes or Gufo is slow | `docs/hermes-performance.md` |
| The cluster or several services are gone, or a restore test | `disaster-recovery` |
| A Postgres is lost, damaged or must go back in time | `database-recovery` |
| A merge did not take effect | `flux-ks-recovery` |
| A volume, mount or node storage fails | `longhorn-recovery` |
| Pods stuck on an NFS mount | `nishir-nfs-recovery` |
| Pods stuck after a network cut between nodes | `partition-zombie-recovery` |
| Certificate errors between apps | `cert-ca-rotation-recovery` |
| A KubeVirt machine blocks Flux | `kubevirt-restart-required-recovery` |

`AGENTS.md` holds the layout rules. When a skill and `AGENTS.md` disagree,
read the files on `main`: they win over both. Say in the PR which one is
outdated.

## 2. Look before editing

```bash
git fetch origin
git checkout -b <branch> origin/main
grep -rn "<name>" apps configs clusters infrastructure --include='*.yaml'
```

- Read the whole directory of the app, then the closest app of the same kind.
  Copy its shape. Do not invent a new one.
- Good models: `apps/metatube` and `apps/metatube-postgres` (web app with a
  database), `apps/maintainerr` (volume and sign-in), `apps/whisper-cpp` (GPU).
- Check that nobody already has an open PR on the same files.
- The objects may already be there. When Git declares what the task asks for
  and it still doesn't work, the cause is a setting inside the app, often in an
  encrypted file. You can read the names of its keys, not their values. Name
  the keys that you suspect and ask for their values or for the change.

## 3. Edit

- Never change a line of an encrypted file (`*.enc.*`) with an editor, not even
  a readable one: its checksum breaks and the app can't start. Load
  `secrets-authoring`. Without the key, stop and give the exact change to the
  maintainer.
- One subject per PR. The point must fit in one sentence.
- No comments that repeat the YAML. Put the reason in the commit message.
- Keep an upstream default unless something justifies the difference, and say
  what in the commit. Delete a setting that repeats a default.
- Prefer the official image, chart or operator. Valkey is the exception: it
  uses Hyperspike.
- Turn vendor telemetry off for a new app. Keep its update check.

## 4. Check

```bash
nix develop   # or direnv; gives kustomize, sops, kubectl, flux
kustomize build apps/<app>/overlays/<overlay> >/tmp/after.yaml
git stash && kustomize build apps/<app>/overlays/<overlay> >/tmp/before.yaml
git stash pop && diff /tmp/before.yaml /tmp/after.yaml
```

Read the diff line by line. Every changed line must be one you wanted.
For a refactor, the diff must be empty.

Then build everything, format and look at the result:

```bash
find apps infrastructure configs clusters -name kustomization.yaml \
  -not -path '*/components/*' | while read -r k; do
  kustomize build "$(dirname "$k")" >/dev/null || echo "FAIL $k"
done
nix fmt
git status --short
```

`nix fmt` must leave only your files changed. A component does not build
alone: build the overlay that uses it.

## 5. Say what it affects

A change to a pod template restarts the app. So does a new value in a
generated Secret or ConfigMap, because its name carries a hash. Before the
merge, answer these in the PR body:

- Which pods restart, and does the app stop meanwhile? One replica, a
  `Recreate` strategy or a `ReadWriteOncePod` volume means yes.
- Does the new pod fit? Compare requests with the free memory of the nodes it
  may run on. On a full node it stays `Pending`.
- Does it need a volume that is rebuilding or being backed up? Wait for that.

## 6. Ask first

Do not do any of these without a clear yes from the maintainer in this task:

- Merge a PR.
- Delete a volume, a claim, a backup, a snapshot, a database `Cluster`, or an
  account.
- Restart or move a database, the sign-in service, DNS, storage or the control
  plane.
- Edit a live object by hand, or suspend Flux.
- Loosen a network policy, a Pod Security label, a privilege or a sign-in.
- Remove something that looks unused. It may be kept on purpose.

When the request breaks a rule here, such as a size that is not a power of
two, say so in one line and follow the request: the rule is a default.

Put the risk and the way back in the question. A yes covers only what you
named.

## 7. Finish

After the merge, check the live result, not the merge:

```bash
flux get kustomizations -A | grep -v True
kubectl -n <namespace> get pods
```

Report what you changed, what you checked, and what you could not check.
Then write down what you learned: a rule for this repository goes into the
matching skill here, in the same PR when you can.

## Pitfalls

- **A green check is not a full check.** CI checks only changed directories,
  and a draft PR skips most jobs. Mark the PR ready before you rely on CI.
- **A live edit does not last.** Flux undoes it at the next run. Use it only
  for a short relief, then fix Git.
- **An object that Git does not declare is not always waste.** Ask before
  deleting it.
- **Never print a decrypted secret**, not even a part of it.

## Verification

Every directory builds, `nix fmt` changes nothing more, the rendered diff
holds only wanted lines, and the PR names what restarts.
