# llama-cpp

Self-hosted llama.cpp inference for `nishir`: the embedding pool —
one `llama-server` router on each of `tulvash` and `kirvesh` (Radeon 780M).
Each is its own StatefulSet, because a pod shares a GPU only by naming the
same ResourceClaim, and a claim belongs to one node: `gpu-tulvash`, shared with
Jellyfin, and `gpu-kirvesh`, shared with Immich. Both claims are in
`clusters/nishir/base/`. The Strix Halo
nodes are left to `apps/gufo/`. Serves
`qwen/qwen3-embedding-4b`, single-node: it loads entirely in its
pod's pool (`--gpu-layers 999` via preset `n-gpu-layers`), so no RPC
peer and no macvlan lane are needed. Flash inference is served by
`apps/gufo/` and remote providers, not by llama.cpp.

## Layout

- `base/` — StatefulSet (one replica, 64Gi `local-path` VCT
  `cache-huggingface`), VPA, preset + prefetch ConfigMap generators. Each node's
  overlay builds it once.
- `components/gpu/` — the GPU claim and the ROCm version override.
- `components/inference/` — what the servers share: Services, HTTPRoutes and
  Envoy `Backend`/`AIServiceBackend`.
- `components/monitoring/` — VMServiceScrape on `/metrics` for embedding,
  at the stack default cadence.
- `overlays/nishir/kirvesh/`, `overlays/nishir/tulvash/` — `base/` once per
  node, with that node's GPU claim.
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

`base/` carries the Envoy AI Gateway objects. `Backend llama-cpp` points
at the router Service (`llama-cpp.shikanime.svc.cluster.local:9931`).
`AIGatewayRoute default` maps each route key to that backend at
`priority: 0` and fails over to `nous` / `openrouter`; route timeouts are
`0s` on the AIGatewayRoute and `600s` on the HTTPRoutes (long
generations).

The `inference` Gateway (overlay `nishir/`) terminates TLS for
`inference.i.shikanime.studio` and stacks two auth layers: mTLS client
certificates (`ClientTrafficPolicy inference`) and API keys
(`SecurityPolicy inference-apikey`, Secret `inference-key`, headers
sanitized before upstream). The same ClientTrafficPolicy raises the
response buffer to 50Mi so embedding vectors clear the ext-proc 32KiB
default.

Remote providers: `nous` and `openrouter` are OpenAI-schema
`AIServiceBackend`; OpenRouter needs `prefix: api/v1`. `z-ai` targets
the CODING-PLAN endpoint with `prefix: api/coding/paas/v4`, `openai`
targets the native OpenAI API, and `google` is OpenAI-schema against
the AI Studio endpoint with `prefix: v1beta/openai`. Provider keys
come from `BackendSecurityPolicy` objects bound to the generated
`*-key` Secrets.

### GLM (Z.ai)

GLM rides the OpenAI-compatible endpoint only; see the request shape
below with `x-ai-eg-model: z-ai/glm-5.4`. The `z-ai` `AIServiceBackend`
reaches Z.ai on the coding-plan path. The Anthropic path
`/anthropic/v1/messages` is not routed to Z.ai and falls through to
the catch-all route.

### OpenAI-compatible models

```text
POST https://inference.i.shikanime.studio/v1/chat/completions
Headers: x-ai-eg-model: <provider/model>
Body: { "model": "<provider/model>", "messages": [...] }
```

Served locally: `qwen/qwen3-embedding-4b`. The
remaining routes go to remote providers, except
`mistralai/mistral-nano-latest`, which goes to `apps/gufo` first, with the
`shikanime/flash-auto` and `shikanime/pro-auto` aliases falling back there
after Z.ai and Mistral, then to DeepSeek, `z-ai/glm-5.4` and
`z-ai/glm-5.3-flash` to the Z.ai coding-plan endpoint, `mistralai/*` to
Mistral, `deepseek/*` to DeepSeek, `openai/*` to OpenAI, `google/*` to the
AI Studio endpoint, and the catch-all to nous/openrouter.

## Web UI

The llama.cpp built-in chat UI (same `:9931` port) is exposed through the
dedicated BYOD `llama-cpp` Gateway (`GatewayClass` + `EnvoyProxy` +
`Gateway` in `overlays/nishir-tailnet/`, tailscale loadBalancerClass) at
`llama-cpp.i.shikanime.studio` / `llama-cpp-gateway.taila659a.ts.net`, behind
authelia OIDC (`SecurityPolicy llama-cpp-oidc-client`) with TLS from the
`studio-shikanime-i-llama-cpp` Certificate. Browser
`/v1` calls are split onto the `llama-cpp-api` HTTPRoute (with the overlay
setting `LLAMA_ARG_CORS_ORIGINS=https://inference.i.shikanime.studio`) so
they get 401 JSON with CORS headers instead of an OIDC redirect.

## Observability and scaling

- `components/monitoring/` exposes the router `:9931/metrics` to vmagent
  (`VMServiceScrape llama-cpp`).
- `vpa.yaml` targets each StatefulSet (`updateMode: InPlace`).
- The router container requests 32Gi, sized from the removed 27B path's
  resident set: 20.5 GiB of UD-Q6_K weights, the 1.9 GiB DFlash2
  Q8_0 drafter, and the 8.5 GiB q8_0 KV of the 262144-token context (16
  of the 65 layers carry KV, `full_attention_interval = 4`). One model
  is resident at a time (`LLAMA_ARG_MODELS_MAX=1`); the 8.8 GiB
  embedding path fits well under it.
