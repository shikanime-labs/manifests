# forgejo-runner

Runs Actions jobs for Forgejo and Codeberg, with Docker's official image beside
the runner to start each job's containers.

The pod has its own user namespace, so its root is nobody on the node. Docker
runs without `privileged`, but needs:

- `SYS_ADMIN` and `NET_ADMIN`, which count only inside the pod
- an unmasked `/proc`
- the `docker.json` seccomp profile and the `docker` containerd runtime, which
  lets the pod manage its own cgroups. Both come from `docker.nix` in
  shikanime-labs/machines, on kirvesh and tulvash only.

The runner container has none of these. Jobs see neither its tokens nor the
Docker socket, and reach only DNS, the internet and Forgejo's gateway. The pod's
priority is below every app, so a busy node evicts it first.

## Labels

- `docker`: `node:22-bookworm`
- `nixos-latest`: `nixos/nix`

A workflow can pick another image with `container:`.

## Layout

- `base/` — Deployment, NetworkPolicy and VPA.
- `overlays/nishir/` — the runner's settings and tokens, its nodes, and the way
  to Forgejo.
