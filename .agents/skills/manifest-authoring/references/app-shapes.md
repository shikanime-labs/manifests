# App Shapes

Most apps follow the same per-app shape, observed across the repo's
existing apps. Read this file when creating a new app tree or when
matching the base layout of an existing app.

## The Common Shape

```text
apps/<app>/
  base/
    <kind>.yaml          # one kind per file, short resource name
    kustomization.yaml   # resources: sorted list
  components/
    tls/                 # optional: opt-in TLS component
    …                    # other optional components
  overlays/
    <cluster>/           # cluster-specific patches
    <cluster>-tailnet/   # tailnet flavor (hostnames), when applicable
```

A base dir typically contains: workload (`sts.yaml` or `deploy.yaml`),
`svc.yaml`, an ingress route (`httproute.yaml` or `httproutes.yaml`),
`vpa.yaml`, optionally `netpol.yaml` and `pvc.yaml`, and a
`kustomization.yaml` — plus optional operator-specific kinds for
inference apps (`aiservicebackend.yaml`, `backend.yaml`,
`backendsecuritypolicy.yaml`, `vmprobe.yaml`, `vmrule.yaml`,
`vmservicescrape.yaml`, `llama-cpp-models-preset`).

## Observed Base Layouts

Exact layouts observed in the repo:

- Plain app (metatube, syncthing, authelia, jellyfin, copyparty,
  forgejo): one of `httproute.yaml` or `httproutes.yaml`, optional
  `netpol.yaml`, workload (`sts.yaml` or `deploy.yaml`), `svc.yaml`,
  `vpa.yaml`, optionally `tcproute.yaml` / `udproute.yaml` / `pvc.yaml`.
- automata base: `httproutes.yaml`, `pvc.yaml`, `svc.yaml`, `vm.yaml`
  (KubeVirt VirtualMachine, no VPA — VMs are sized at the VM spec, not
  by VPA).
- qbittorrent base: `httproute.yaml`, `netpol.yaml`, `pvc.yaml`,
  `svc.yaml`, `vpa.yaml`.
- blackbox base: `blackbox-config` dir, `deploy.yaml`, `netpol.yaml`,
  `svc.yaml`, `vmprobe.yaml`, `vmrule.yaml`, `vpa.yaml` (probing app, so
  it carries a VMRule + VMProbe, not an HTTPRoute).
- inference / llama-cpp-rpc-head / llama-cpp base:
  `aiservicebackend.yaml`, `backend.yaml`, optional
  `backendsecuritypolicy.yaml`, `httproute.yaml`, optional
  `httproutefilter.yaml`, optional `llama-cpp-models-preset` +
  `llama-cpp-prefetch` (these are ConfigMap-style presets, not workload
  kinds), workload (`sts.yaml` or `deploy.yaml`), `svc.yaml`, optional
  `vmrule.yaml` + `vmservicescrape.yaml` (the head node ships
  monitoring; the worker does not).

The inference apps are the one place the "one workload kind per file"
norm bends: Envoy AI Gateway apps carry several CRDs in base
(`AIServiceBackend`, `Backend`, `HTTPRoute`, `HTTPRouteFilter`,
`BackendSecurityPolicy`) because those CRDs together describe one
logical model endpoint. When in doubt, follow the existing app in the
same class rather than invent a new split.

## File Naming

One kind per file otherwise. The file is named by the short kube resource
name: `sts.yaml`, `deploy.yaml`, `svc.yaml`, `httproute.yaml`,
`httproutes.yaml`, `netpol.yaml`, `vpa.yaml`, `pvc.yaml`, `hr.yaml`,
`ns.yaml`, `helmrepo.yaml`, `cronjob.yaml`, `recurringjob.yaml`,
`vmrule.yaml`, `vmservicescrape.yaml`, `vmprobe.yaml`,
`secret_provider_class.yaml`.

## Base Kustomization Shape

A base kustomization lists its `resources:` sorted alphabetically,
optionally carries an `images:` block for tag rewrites, and is otherwise
minimal. Observed (metatube base, clusters/nishir/base,
clusters/telsha/base):

```yaml
resources:
  - httproute.yaml
  - netpol.yaml
  - sts.yaml
  - svc.yaml
  - vpa.yaml
images:
  - name: metatube
    newName: ghcr.io/metatube-community/metatube-server
    newTag: 1.4.0@sha256:04d58879b76624e180cfdb24cde042b657189eabd3bd4cba851f1d56f7a5be82
```

Write `resources:` in sorted order. Do not write unsorted and promise to
sort later. Do not hand-edit generated kustomization YAML to fix
sorting — fix the generating source and re-render.
