# hakurei-vcluster

[vCluster](https://www.vcluster.com) for the Hakurei game: a Kubernetes API of
its own that runs its pods on nishir's nodes, all in nishir's `hakurei` namespace.
It holds [hakurei](../hakurei), [hakurei-downloads](../hakurei-downloads),
[hakurei-flagd](../hakurei-flagd), [hakurei-postgres](../hakurei-postgres) and
their own CloudNativePG operator.

It uses the open source image, `vcluster-oss`. The chart's default image and
custom resource syncing need a license, which is why the operator runs inside
instead of sharing nishir's.

## How Flux deploys into it

vCluster writes a kubeconfig to the `hakurei-kubeconfig` Secret in the
`hakurei` namespace. The `cloudnative-pg` HelmRelease and the
`apps-postgres-hakurei`, `apps-hakurei-flagd`, `apps-hakurei` and
`apps-hakurei-downloads` Kustomizations are in that namespace because Flux
reads a kubeconfig only from its own namespace. Don't export the Secret to
`flux-system`: vCluster would then need the right to read everything there,
including the SOPS key.

## What stays outside

The HTTPRoutes and network policies are ordinary nishir resources. The routes
attach to the shared `nishir` gateway and point at `hakurei-x-hakurei-x-hakurei`
and `hakurei-downloads-x-hakurei-x-hakurei`, the names that vCluster gives those
Services on nishir. Only Flux reaches the virtual cluster's API, and only the
gateway reaches the game and the download server.

The OpenTelemetry collector is nishir's too. `replicateServices` gives it a
Service inside, because names under `cluster.local` don't resolve to nishir's
Services there. For that, vCluster may read Services and Endpoints in all of
nishir's namespaces, but not change them.

Nishir's admission policies apply to the pods, but after the virtual cluster has
checked them. Pods in a `restricted` namespace inside must set their own security
context.

vCluster applies a later change to its DNS settings inside, but not to the copy
that its DNS pods read, the `coredns-x-kube-system-x-hakurei` ConfigMap on
nishir. Check that ConfigMap after such a change.

## Access

```sh
kubectl -n hakurei get secret hakurei-kubeconfig -o jsonpath='{.data.config}' |
  base64 -d >hakurei.kubeconfig
kubectl -n hakurei port-forward svc/hakurei 8443:443 &
kubectl --kubeconfig hakurei.kubeconfig --server https://localhost:8443 \
  get pods -A
```

## Layout

- `base/` — vCluster and its operator (HelmReleases), HTTPRoutes, NetworkPolicy,
  VPA.
- `components/monitoring/` — the game's alert.
- `components/otel/` — makes nishir's collector reachable inside.
- `overlays/nishir/` — the two hostnames on the shared gateway.
- `overlays/nishir-tailnet/` — labels.
