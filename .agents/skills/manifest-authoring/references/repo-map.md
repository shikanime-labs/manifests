# Repo Map

The repo separates concerns into five top-level trees plus a sixth
bootstrap tree. Read this file when deciding which tree a new resource
belongs to, or when touching `infrastructure/`, `configs/`, or
`bootstraps/`.

## Trees

| Tree                          | Owns                                            |
| ----------------------------- | ----------------------------------------------- |
| `apps/<app>/`                 | Application workloads. One dir per app.         |
| `apps/<app>/base/`            | Resources common to every cluster the app runs on. |
| `apps/<app>/components/`      | Optional Kustomize components (e.g. `tls/`, `ftp/`, `v4l/`, …). |
| `apps/<app>/overlays/<cluster>/` | Cluster-specific patches/config for `<cluster>`. |
| `apps/<app>/overlays/<cluster>-tailnet/` | Tailnet flavor overlay (hostnames) for `<cluster>`. |
| `clusters/<cluster>/`         | Cluster entrypoint, made of Flux resources.     |
| `clusters/<cluster>/base/`    | `ks.yaml`, which applies the cluster's `configs/default/` overlay, and Flux's own settings. |
| `clusters/<cluster>/components/` | Cluster-wide components (tls, tailscale, longhorn, monitoring, …). |
| `clusters/<cluster>/overlays/<overlay>/` | Build entrypoint composing base + components + app overlays. |
| `infrastructure/<operator>/`  | Per-operator platform deployments, mostly Flux `HelmRelease` + `helmrepo.yaml`; some carry base `ns.yaml`, `vpa.yaml`, and a `components/monitoring/` block. |
| `configs/<area>/`             | Global, operator-dependent config NOT tied to a single app (storage classes, issuers, mutations, machine templates). |
| `configs/default/`            | Kubernetes-native resources: namespaces, shared PVCs, default policies. `base/` is shared by every cluster, `overlays/<cluster>/` is specific to one. |
| `bootstraps/<cluster>/`       | Out-of-band controller/operator installation (Flux `HelmChart` resources). The Kustomize overlays assume these already exist. |

## Placement Rules

Reading the file tree is enough to answer "where does this go?" in most
cases:

- **App-owned resource** → `apps/<app>/`. If it differs per cluster, put
  the common part in `base/` and the per-cluster patch in
  `overlays/<cluster>/`.
- **Cluster-shared resource** (namespace, shared PVC, default policy) →
  `configs/default/base/` if every cluster has it, else
  `configs/default/overlays/<cluster>/`.
- **Cluster-wide component** consumed by many apps (monitoring scrape,
  tailscale, longhorn settings) →
  `clusters/<cluster>/components/<name>/`.
- **Operator/platform deployment** (cert-manager, longhorn, gatekeeper,
  envoy) → `infrastructure/<operator>/`.
- **Global config not app-tied** (storage class, recurring jobs,
  issuers, machine templates) → `configs/<area>/`.
- **Bootstrap controller install** (the operator the overlays assume
  exists) → `bootstraps/<cluster>/`.

## Infrastructure Operators

Most operators in `infrastructure/<operator>/` are Flux `HelmRelease`
(`*hr.yaml`) plus a `helmrepo.yaml` per source, with a base `ns.yaml` and
optional `vpa.yaml` and a `components/monitoring/` block. Observed
trees: `cert-manager`, `longhorn`, `gatekeeper`, `envoy-gateway`,
`envoy-ai-gateway`, `tailscale`, `trust-manager`, `victoria-metrics`,
`grafana-operator`, `kubevirt`.

A multi-chart operator merges its charts into one multi-doc `hr.yaml`
and deploys into a matching `<operator>-system` namespace via
`targetNamespace` (e.g. `infrastructure/envoy/` →
`envoy-gateway-system`).

KubeVirt is the documented exception: it has no official Helm chart, so
it uses the upstream operator + CR manifest pair instead of the
`HelmRelease` pattern
(`infrastructure/kubevirt/base/kustomization.yaml` pulls the operator
YAML from the release URL and adds local `netpol.yaml` + `vpa.yaml`).
KubeVirt requires `/dev/kvm` on every node that should run VMs (nested
virt if nodes are themselves VMs), and the operator manifest already
sets the `kubevirt-system` namespace to the `privileged` Pod Security
Standard.

## Configs

`configs/<area>/` holds shared resources that are not tied to a single
app: storage classes, issuers, mutations, machine templates, recurring
jobs. Observed: `cert-manager`, `cluster-api`, `gatekeeper`, `longhorn`,
`node-feature-discovery`, `tailscale`. Structure mirrors the app shape:
`base/` for shared resources, `overlays/<cluster>/` for cluster-specific
patches.

## Bootstraps

`bootstraps/<cluster>/` holds `HelmChart` resources that install the
controllers and operators the Kustomize overlays assume already exist.
The overlays do not install these — they assume them.
