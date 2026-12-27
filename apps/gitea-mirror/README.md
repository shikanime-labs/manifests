# Gitea Mirror

Auto-mirror of GitHub orgs/repos into Forgejo: a single-replica StatefulSet
polling `GITEA_URL` (forgejo.shikanime.svc.cluster.local) into the
`infinity-blackmirror` organization, with `AUTO_MIRROR_REPOS`,
`MIRROR_ISSUES`/`LABELS`/`MILESTONES`/`PULL_REQUESTS`/`RELEASES`/`WIKI` and
friends enabled. Serves a small web UI on :80 (pod port 4321) and stores state
on the 16Gi `data` volumeClaimTemplate.

## Layout

- `base/` — httproute.yaml, sts.yaml (mirror env, :4321), svc.yaml (http :80),
  vpa.yaml.
- `components/forgejo/` — `GITEA_URL`, LFS, organization, and visibility
  environment.
- `overlays/nishir/` — cert.yaml, gateway.yaml, patch-sts.yaml with
  NODE_EXTRA_CA_CERTS + envFrom `gitea-mirror-env`, HTTPRoute patches.
- `overlays/nishir-tailnet/` — tailscale EnvoyProxy + GatewayClass, labels,
  HTTPRoute hostname appends for `gitea-mirror-gateway.taila659a.ts.net`,
  secretGenerator from `gitea-mirror-env/.enc.env`.
