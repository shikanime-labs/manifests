# forgejo-runner

Runs Actions jobs for Forgejo and Codeberg, each job in its own pod.

The runner has no container engine. It hands each job to
[runner-k8s-plugin](https://git.erwanleboucher.dev/eleboucher/runner-k8s-plugin),
a sidecar that creates a Kubernetes Job in this namespace and runs the steps in
it. The runner's plugin protocol is experimental, so update both images
together.

Job pods run as root in their own user namespace, which is nobody on the node.
They get no Kubernetes token, and reach only DNS, the internet and Forgejo's
gateway. Their priority is below every app, so a busy node evicts them first.

## Labels

- `docker`: `node:22-bookworm`
- `nixos-latest`: `nixos/nix`

A workflow can pick another image with `container:`. Images can't be built with
Docker in a job, and `actions/cache` is off.

## Layout

- `base/` — Deployment, ServiceAccount and its Role, NetworkPolicies, VPA, and
  the pod of each label in `forgejo-runner-podspecs/`.
- `overlays/nishir/` — the runner's settings and tokens, and the way to
  Forgejo.
