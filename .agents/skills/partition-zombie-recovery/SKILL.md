---
name: partition-zombie-recovery
description: Use when pods or Longhorn shares stay stuck after a node was cut off from the network.
version: 0.2.1
author: Shikanime Deva, Hermes Agent
license: Apache-2.0
platforms: [linux, macos]
metadata:
  hermes:
    tags: [kubernetes, longhorn, partition, zombies, recovery, nishir]
    related_skills: [longhorn-recovery, nishir-nfs-recovery]
---

# Partition Zombie Recovery (nishir)

A CP↔worker partition blip strands kubelet and longhorn-controller work on
the far side: pods the API marks terminating but no runtime ever confirmed,
plus Longhorn control-plane records the controller lost track of. Everything
stays wedged 10+ minutes after connectivity heals. Not XFS, not stale-NFS —
the volume and its consumers were healthy before the blip.

## Symptom signature (one incident window)

- Pods stuck `Init`/`ContainerCreating` with `.metadata.deletionTimestamp`
  set but no runtime container: agent `crictl ps -a` shows nothing for the
  pod; kubelet `restartCount` 0 since before the blip.
- `Waiting for volume share to be available` on an RWX volume whose
  share-manager sits 0/1, while the volume reports
  `state=attaching rob=unknown`.
- A `state=stopped` engine CR is the smoking gun — procedure step 3.

## Triage gate

Apply only when the volume's consumers were healthy **before** the blip.
Pre-existing wedges have their own skills: `Failed to recover intents` on
the share-manager or mount exit 32 is dirty-XFS territory →
`longhorn-recovery`; share-manager Running with stale mount IPs →
`nishir-nfs-recovery`.

## Procedure

Reads may use the fleet kubeconfig; **every write goes through CP admin**
(`ssh root@ashira`, `K=/var/lib/rancher/rke2/bin/kubectl`) — the agent
identity is read-mostly and its writes 403.

1. **Sweep the husks.** List pods carrying a deletionTimestamp from the
   incident window, force-delete each with
   `--force --grace-period=0 --wait=false`, let the controller recreate.
   Recreation lands on a different node.
2. **Force-delete stale-mount pods** the same way: `CreateContainerError`
   plus CSI `stat: input/output error` on the host node.
3. **Fix the longhorn chain, bottom-up.** Volume `attaching` with a
   `stopped` engine CR means the controller lost the engine and will not
   restart it unprompted. Force-delete it:
   `kubectl delete engines.longhorn.io <volume>-e-0 -n longhorn-system
   --force --grace-period=0 --wait=false`. The controller recreates the
   CR, and the volume flips `attached/healthy` within ~30 s.
4. **Verify the unwound chain in order:** share-manager 1/1 → consumer
   pods leave `Init` → Service endpoints populate → the next Job/cron
   slot ends `Completed` (proves auth, API, and storage end to end).
5. **Sweep dead `Error` pods** from missed Job slots in the background:
   each delete crawls through dead-kubelet timeouts, so loop with long
   timeouts. Keep the newest slot as evidence.

## Detection sweep

`scripts/sweep.py` is the fleet read-only surface for this class (the
manifests#3664 audit gap): it walks every Longhorn engine CR, every pod
holding a deletionTimestamp, and every share-manager, and exits nonzero
when a wedge signature exists.

```bash
python3 .agents/skills/partition-zombie-recovery/scripts/sweep.py \
  --ssh-host root@ashira
```

- FINDING: a non-running engine whose volume sits `attaching`/`detaching`,
  a `stopped` engine on an attached volume (controller lost it — the
  #3658 signature), a pod deleting longer than 15m, or a 0/1
  share-manager whose volume is not attached.
- Baseline, NOT findings: share-managed engines read `state=unknown`
  while healthy on this fleet, and detached volumes idle their engines.
  Never "fix" an `unknown` engine — there is nothing stuck.
- Exit 1 = findings exist; the printed lines are the evidence.

## Pitfalls

- A stale `volumeattachments.longhorn.io` record is usually **not** the
  blocker when consumers were healthy pre-blip — ours was 112 d old and
  harmless. Its delete can also hang on a finalizer (empty `.spec`, also
  from the partition); use `--force --grace-period=0 --wait=false`.
- Deleting an engine CR is safe only in `state=stopped`. A
  running-but-degraded engine is a rebuild path — never delete it.
- The 0/1 share-manager is a symptom, not the failure: restarting or
  deleting it before fixing the engine just churns it.
- rke2 agents run containerd at
  `unix:///run/k3s/containerd/containerd.sock` for crictl forensics.
- Dead-slot pods created before a hardening-webhook rollout are
  update-trapped: any patch/replace re-defaults the spec against the
  current webhook and dies `spec: Forbidden`, and pods have no
  `/finalizers` subresource. A husk carrying
  `batch.kubernetes.io/job-tracking` with its Job already gone is
  cosmetic — leave it; judge the cron by fresh slots only.
- Dead-slot `Error` pods while the app was down are expected churn —
  judge the cron by a fresh slot only.

## Verification

`scripts/sweep.py` exits 0, the share answers from a pod that uses it, and a
fresh run of each CronJob completes.
