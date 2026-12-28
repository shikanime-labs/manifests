# immich-ml

Immich machine-learning service (ghcr.io/immich-app/immich-machine-learning):
CLIP/face/text recognition for the immich server, on :3003, reachable only
from the immich pod (NetworkPolicy). Model caches are ephemeral emptyDirs
(cache-huggingface, cache-matplotlib, config-matplotlib).

## Layout

- `base/` — Deployment, Service, NetworkPolicy, VPA.
- `overlays/nishir/` — runs on sashina, on the processor. The only Intel GPUs
  are on the control-plane nodes, which don't have the memory for it: it peaks
  near 5 GiB when Immich reprocesses the whole library.
- `overlays/nishir-tailnet/` — `nishir-media` labels.
