# Fleet alerting rules

Beyond the alerts shipped with each chart, the fleet carries its own
`VMRule` objects for failure classes that only this fleet exhibits: comin
deploy wedges, node-local DNS poisoning the node, restart storms under
node pressure, and Longhorn snapshot integrity races. This page is the
catalog: what each rule means and how to triage it. The rules themselves
live in the paths named per section.

## comin deploy state

`configs/victoria-metrics/overlays/nishir/vmrule.yaml`, group
`comin.rules`. The exporter runs per host; every rule is `max by
(instance)`.

| Alert | Condition | Meaning and triage |
| --- | --- | --- |
| `CominBuildFailed` | build failed 30m | comin does not retry a failed build: the host stays pinned to its previous generation until a new commit re-queues it. Rebuild manually or land a trigger commit. |
| `CominDeployFailed` | deploy failed 15m | Activation or switch error; the host may run a stale or broken generation. Check the comin journal. |
| `CominSuspended` | suspended 1h | Deploys are frozen on this host by design or accident; confirm the suspension is intentional. |
| `CominScraperGone` | `up{job="comin"} == 0` 30m | No deploy-state signal at all: the vmagent scrape or the host is down. This is the blind spot that let a two-week builder wedge pass unnoticed (machines#1651). |

## node-local DNS forward health

Same file, group `node-local-dns.rules`.

`NodeLocalDNSForwardHealthcheckFailing` fires when
`coredns_forward_healthcheck_broken_total` increases for 15m. When the
forward plugin marks the cluster DNS upstream broken it never recovers on
its own: every pod on that node gets SERVFAIL for public names while the
cache keeps answering its own health probe, so liveness never restarts it.
The fix is a pod restart of `node-local-dns` on the affected node — the
alert exists precisely because nothing self-heals.

## Restart pressure

Same file, group `restart-pressure.rules`. Both clauses require
`kube_pod_status_ready{condition="true"} == 1`: a pod that is Ready while
accumulating restarts is the failure these rules hunt; a plainly crashlooping
pod is already covered by generic crashloop alerts.

- `PodRestartStorm` — more than 10 restarts in 24h while Ready. Usually
  node-wide pressure (IO/CPU saturation) rather than the workload: correlate
  co-timed restarts across pods on the same node before blaming the app
  (manifests#3574 pattern). The Ready clause was added in #3671 to stop the
  rule double-firing on ordinary crashloops.
- `PodSlowRestartAccumulator` — lifetime restarts above 100 while Ready: a
  slow crashloop hiding behind a green surface. Root-cause via
  `lastState.terminated` reason instead of restarting the pod; lifetime
  averages as low as ~3/day have masked real faults (manifests#3650).

## Node resolver health

`apps/blackbox/components/monitoring/node-resolver-vmrule.yaml`, group
`node-resolver.rules`. These probe each node's `systemd-resolved` directly
(`registry.k8s.io`, `--cache=no`), so they catch node-level breakage while
in-cluster DNS stays green — the #3480 class.

- `NodeResolverDown` — resolution failing for 10m. Node-local pulls, comin
  updates and kubelet lookups wedge. Triage order: the node's upstream in
  `/etc/systemd/resolved.conf`, then NTP/clock (the #3481 fushi clock skew
  produced resolver timeouts), then `dig` from the node itself before
  blaming blocky.
- `NodeResolverSlow` — live resolution latency above 5s for 15m. Degraded
  upstream or saturated node; image pulls and comin updates will start
  timing out at their own deadlines soon.

## Longhorn orphaned storage

Same nishir overlay file, group `longhorn-storage.rules`.

- `LonghornVolumeDetachedStale` — detached 7d: the volume pins its full
  provisioned capacity while serving nothing. Confirm the owner workload is
  gone, snapshot if the data matters, delete.
- `LonghornReleasedPV` — `Released` 24h: the claim is gone but the reclaim
  policy retains the volume and its data forever.

Both point at the reclaim runbook: `docs/longhorn-orphan-reclaim.md`.

## Longhorn snapshot integrity (log-based)

`infrastructure/longhorn/components/monitoring/vmrule.yaml`, group
`longhorn-logs.rules` — a `type: vlogs` group, so the rule is LogQL over
longhorn-manager logs, not a metric.

`LonghornSnapshotIntegrityCheckFailed` extracts `FailedSnapshotDataIntegrityCheck
for volume <volume>` events per 10m window. Known cause: the integrity cron
(`0 0 */7 * *`) overlaps the hourly snapshot retention purge on this fleet,
and a purge/coalesce race can make replicas hash different bytes
(longhorn/longhorn#14096, fixed upstream in v1.14.0) — see manifests#3573
for the forensic recipe. Triage: verify the surviving snapshot chain
checksums before treating it as real corruption.

## Adding a fleet rule

Fleet-specific rules ride a `VMRule` next to the app or node component that
owns the signal (per the sections above), with a `summary` annotation that
names the triage action, not just the symptom. Metric rules go through the
vmagent scrape path; log rules need `type: vlogs` and VictoriaLogs streams.
