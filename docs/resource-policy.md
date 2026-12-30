# Uniform resource request policy — nishir fleet

Codifies the sizing rule every workload in this repo follows, replaces
per-workload judgement calls.

## The rule

| workload class | template request | VPA |
|---|---|---|
| VPA-managed (default) | = `status.recommendation.target` | InPlace, cap 2-4x |
| GPU / unified-memory | cgroup working set peak on a tainted node, plus GPU memory elsewhere | memory out of VPA scope |
| cache / page-cache floor | peak RSS × 1.3 (explicit) | minAllowed = floor |

- **request** is what the scheduler books; it must equal the workload's p90
  measured usage (VPA `status.recommendation.target`).
- **limits do not exist** on this fleet, apart from Envoy proxies (512Mi, 1Gi
  for the shared gateway, 2Gi for inference), Jellyfin (2Gi, because it shares a
  node with etcd), Immich's machine learning (6Gi), Immich's server (12Gi,
  because its 17 GiB peaks evicted other pods) and what charts set themselves —
  a limit only ever throttles; bursts draw from spare node capacity.
- **the pods of a node share its allocatable memory**: the kubelet evicts once
  their working sets add up to more, even when the node itself still has free
  memory. It starts with pods that use more than they request.
- **efficiency** is `usage / request`. Healthy band 40-85%. Under 30% is
  over-requested; over 100% is fine only when the container has no limit.
- **drift** is `request / VPA target`. 0.8-2.0× is in-band. Over 2× for two
  consecutive audits = land a re-alignment PR. Under 0.8× = raise before the
  next node-pressure event.
- A request above the VPA target is legitimate only when written down as a
  floor class (GPU, page cache) or a VPA cap (forgejo's 3Gi cap against a
  29.4Gi uncapped target, about 98% of it reclaimable page cache).
- **floors from history**: a container whose 30-day peak RSS passes its request
  or cap gets a VPA `minAllowed` near that peak and a cap above it.
- **every VPA sets both bounds**: `minAllowed` is about the 30-day p95 RSS with
  15% headroom (64Mi at least, 32Mi for sidecars, 160Mi for Postgres, whose
  shared memory RSS misses); `maxAllowed` is above the 30-day peak. The
  recommender's own per-pod minimum is 64Mi instead of the default 250Mi, so
  small apps stop over-booking.

## Scratch volumes

Every `emptyDir` has a `sizeLimit`, so that one pod can't fill its node's disk
or memory. On nishir, a volume that sets none gets 1Gi when its pod is created.
Set another value where the default doesn't fit: going over the limit evicts
the pod, or fails the write when the medium is `Memory`.

## Enforcement

The audit re-derives per workload: replicas, request, measured use, efficiency
band, VPA target, drift. Any workload outside band for two consecutive audits
becomes a PR. Charts ship requests in HelmRelease values; apps in the STS
template. Both are re-read from `kubectl top` / VPA status at audit time,
never from defaults.
