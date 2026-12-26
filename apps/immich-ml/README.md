# immich-ml

Immich machine-learning service (ghcr.io/immich-app/immich-machine-learning
v3.4.3-openvino): CLIP/face/object recognition for the immich server, on
:3003, reachable only from the immich pod (NetworkPolicy). Model caches are
ephemeral emptyDirs (cache, cache-huggingface, cache-matplotlib,
config-matplotlib).

## Layout

- `base/` — Deployment, Service, NetworkPolicy, VPA.
- `overlays/nishir/` — OpenVINO (`*-openvino` image) ML hardware acceleration:
  /dev/dri hostPath + privileged container, QSV node affinity,
  `IMMICH_MACHINE_LEARNING_GPU_ACCELERATION=true`.
- `overlays/nishir-tailnet/` — `nishir-media` labels.
