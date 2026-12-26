# llama-cpp

Self-hosted llama.cpp inference for `nishir`: the embedding pool —
a `llama-server` router (StatefulSet `llama-cpp`, 2 replicas) on the UM880
nodes `krensha`/`kirvesh`/`tulvash` (Radeon 780M) via
`feature.node.kubernetes.io/pci-0300_1002.present` affinity, one pod per node
(required `podAntiAffinity` on `kubernetes.io/hostname`). The Strix Halo
nodes are left to `apps/halogen-flash/`. Serves
`qwen/qwen3-embedding-4b`, single-node: it loads entirely in its
pod's pool (`--gpu-layers 999` via preset `n-gpu-layers`), so no RPC
peer and no macvlan lane are needed. Flash inference is served by
`apps/halogen-flash/` and remote providers, not by llama.cpp.

## Layout

- `base/` — StatefulSet (2 replicas, per-replica 64Gi `local-path`
  VCT `cache-huggingface`), Service, Envoy `Backend`/`AIServiceBackend`,
  HTTPRoutes, VPA, preset + prefetch ConfigMap generators.
- `components/monitoring/` — VMServiceScrape on `/metrics` for embedding,
  at the stack default cadence.
- `overlays/nishir/` — monitoring component, BYOD `llama-cpp` Gateway
  pieces (Certificate per host, Gateway, GatewayConfig, SecurityPolicy
  OIDC), gateway netpol, OIDC/env secrets.
- `overlays/nishir-tailnet/` — hostname appends + five-key label set.

## Model loading (prefetch init container)

An init container (`model-prefetch`, `ghcr.io/shikanime-labs/machines/
huggingface` image) runs `llama-cpp-prefetch/entrypoint.sh`: one
`hf download` per preset model, in parallel with per-PID error
propagation, into flat `/models/<Model>-<Quant>/` directories on the
per-replica 64Gi `local-path` VCT `cache-huggingface` (~2x the
~33 GiB of prefetched models). The
volume is mounted a
second time at the image's native HF cache path
(`/home/huggingface/.cache/huggingface`) because the init container root
filesystem is read-only. The serving container mounts the same PVC at
`/models` and at `/home/llama.cpp/.cache/huggingface`.

The preset (ConfigMap `llama-cpp-models-preset`, mounted at
`/etc/llama-cpp/preset`) maps route keys to local `model =` paths. The
preset refs must stay 1:1 with the prefetch script's
`--include`/`--local-dir` pairs; review enforces this. The router serves
one resident model (`LLAMA_ARG_MODELS_MAX=1`, autoload on): the first
request targeting a model loads it, and requesting another evicts it.

Preset sections and tuning keys:

- `qwen/qwen3-embedding-4b` → `Qwen3-Embedding-4B-Q6_K`:
  `embeddings = true`.

Route-key rules:

- The preset section name MUST match the `x-ai-eg-model` route key
  exactly (`aigatewayroute.yaml`); the router looks the requested model
  up by section name.
- `embeddings = true` is per-model on purpose: pod-wide
  `LLAMA_ARG_EMBEDDINGS=true` restricts every child to embedding-only
  mode and aborts generative models at first decode; without the
  per-model key `/v1/embeddings` returns 501.
- `load-mode = dio` roughly halves cold load on the warm cache pair.
  `ubatch/batch` bypasses the router-wide embeddings clamp that forces
  `n_batch` to `n_ubatch` on every child.
- Leader env fixes flash attention on with a q8_0 KV cache
  (`LLAMA_ARG_FLASH_ATTN=on`, `LLAMA_ARG_CACHE_TYPE_K/V=q8_0`).

## GPU backend

The x86_64 image builds against ROCm: new-architecture graphs abort at
first decode on RADV
([ggml-org/llama.cpp#29028][radv-abort]);
the fleet flip is
[shikanime-labs/machines#1357][m1357].

The image carries no gfx1103 (Radeon 780M) kernels, so
`HSA_OVERRIDE_GFX_VERSION=11.0.2` makes ROCm load the gfx1102 ones.

[radv-abort]: https://github.com/ggml-org/llama.cpp/issues/29028
[m1357]: https://github.com/shikanime-labs/machines/pull/1357

## Envoy AI Gateway

`base/` carries the Envoy AI Gateway objects; `Backend llama-cpp` points at
the router headless Service fqdn
`llama-cpp-headless.shikanime.svc.cluster.local:9931`.

## Web UI

The llama.cpp built-in chat UI (same `:9931` port) is exposed through the
dedicated BYOD `llama-cpp` Gateway (`overlays/nishir/gateway.yaml`) at
`llama-cpp.i.shikanime.studio` / `llama-cpp-gateway.taila659a.ts.net`, behind
authelia OIDC (`SecurityPolicy llama-cpp-oidc-client`) with TLS from the
`studio-shikanime-i-llama-cpp` Certificate; the tailscale `GatewayClass` +
`EnvoyProxy` live in `apps/inference/overlays/nishir-tailnet/`. Browser
`/v1` calls are split onto the `llama-cpp-api` HTTPRoute (with the overlay
setting `LLAMA_ARG_CORS_ORIGINS=https://inference.i.shikanime.studio`) so
they get 401 JSON with CORS headers instead of an OIDC redirect.

## Observability and scaling

- `components/monitoring/` exposes the router `:9931/metrics` to vmagent
  (`VMServiceScrape llama-cpp`).
- `vpa.yaml` targets the StatefulSet (`updateMode: InPlace`).
- The router container requests 10Gi memory and 63m cpu.
