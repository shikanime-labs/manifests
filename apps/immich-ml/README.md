# immich-ml

Immich machine-learning service (ghcr.io/immich-app/immich-machine-learning):
CLIP/face/text recognition for the immich server, on :3003, reachable only
from the immich pod (NetworkPolicy). Model caches are ephemeral emptyDirs
(cache-huggingface, cache-matplotlib, config-matplotlib).

## Layout

- `base/` — Deployment, Service, NetworkPolicy, VPA.
- `components/gpu/` — ROCm on a Radeon 780M, shared with `apps/whisper-cpp`
  through its `whisper-cpp-gpu` claim, so both run on the same UM880 node. The
  Intel GPUs are on the control-plane nodes, which don't have the memory for
  it: it peaks near 5 GiB when Immich reprocesses the whole library.
- `overlays/nishir/` — GPU component.
- `overlays/nishir-tailnet/` — `nishir-media` labels.
