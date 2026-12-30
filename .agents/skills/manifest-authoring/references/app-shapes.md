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
- An app with a database: its base names no database. The connection is in
  `components/postgres` or `components/valkey`, and the database is its own
  app, `apps/<app>-postgres`. See `database-authoring`.
- A GPU app: the claim and the priority class are in `components/gpu`.
- qbittorrent base: `httproute.yaml`, `netpol.yaml`, `pvc.yaml`,
  `svc.yaml`, `vpa.yaml`.
- blackbox base: `blackbox-config` dir, `deploy.yaml`, `netpol.yaml`,
  `svc.yaml`, `vmprobe.yaml`, `vmrule.yaml`, `vpa.yaml` (probing app, so
  it carries a VMRule + VMProbe, not an HTTPRoute).
- inference base: `aigatewayroute.yaml`, `backend.yaml`,
  `aiservicebackend.yaml` and the policies, without a workload. See
  `inference-authoring`.
- llama-cpp, gufo, whisper-cpp: the workload in base, and the gateway's
  `backend.yaml` and `aiservicebackend.yaml` in `components/inference`.

When in doubt, follow the existing app in the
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
minimal. Observed (metatube base):

```yaml
resources:
  - deploy.yaml
  - httproute.yaml
  - netpol.yaml
  - svc.yaml
  - vpa.yaml
images:
  - name: metatube
    newName: ghcr.io/metatube-community/metatube-server
    newTag: <version>@sha256:<digest>
```

Write `resources:` in sorted order. Do not write unsorted and promise to
sort later. Do not hand-edit generated kustomization YAML to fix
sorting — fix the generating source and re-render.
