# catbox

KubeVirt VM where the automata agent runs its commands
(`ghcr.io/shikanime-labs/machines/catbox`, a NixOS containerDisk built in
shikanime-labs/machines). It boots on amd64 nodes and rebuilds its root disk on
every start.

The only port is SSH, open to the `hermes-agent` pod. People log in over
Tailscale, as `operator-6o@catbox.taila659a.ts.net`.

## Layout

- `base/` — VirtualMachinePool, Service (:22), NetworkPolicy.
- `overlays/nishir/` — the `hermes-data` claim (`operator-6o`'s home), the
  pod's public key, and cloud-init with the fixed SSH host key.
- `overlays/nishir-tailnet/` — the VM's sops key.

`hermes-data` is bound to a fixed Longhorn volume, so Flux never prunes it.
