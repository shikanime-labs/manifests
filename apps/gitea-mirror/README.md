# gitea-mirror

Auto-mirror of GitHub orgs/repos into Forgejo: a single-replica StatefulSet
polling `GITEA_URL` (forgejo.shikanime-forge.svc.cluster.local) into the
`infinity-blackmirror` organization, with `AUTO_MIRROR_REPOS`,
`MIRROR_ISSUES`/`LABELS`/`MILESTONES`/`PULL_REQUESTS`/`RELEASES`/`WIKI` and
friends enabled. Serves a small web UI on :80 (pod port 4321) and stores state
on the 16Gi `data` volume.

## Layout

- `base/` — StatefulSet (:4321), Service (:80), HTTPRoutes, VPA.
- `components/forgejo/` — the address of Forgejo and the mirror settings.
- `overlays/nishir/` — Certificate, Gateway, forgejo component.
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, tailnet hostname, and
  the `gitea-mirror-env` Secret.
