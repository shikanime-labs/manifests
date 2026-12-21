# llama-cpp

Self-hosted llama.cpp inference for `nishir`: the embedding pool —
a `llama-server` router (StatefulSet `llama-cpp`, 2 replicas, one pod
per Strix Halo MS-S1 node `kushira`/`sashina` via
`feature.node.kubernetes.io/pci-0380_1002.present` affinity plus
required `podAntiAffinity` on `kubernetes.io/hostname`). Serves
`qwen/qwen3-embedding-4b`, single-node: it loads entirely in its
pod's pool (`--gpu-layers 999` via preset `n-gpu-layers`), so no RPC
peer and no macvlan lane are needed. Flash inference is served by
`apps/halogen-flash/` and remote providers, not by llama.cpp.

## Layout

- `base/` — StatefulSet (2 replicas, per-replica 64Gi `longhorn-scratch`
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
per-replica 64Gi `longhorn-scratch` VCT `cache-huggingface` (~2x the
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
remaining routes go to remote providers only: `qwen/qwen4-35b-a3b` to
`apps/halogen-flash` with the `shikanime/auto` alias falling back there
when z-ai is unavailable, `z-ai/glm-5.4` and
`z-ai/glm-5.3-flash` to the Z.ai coding-plan endpoint, `mistralai/*` to
Mistral, `deepseek/*` to DeepSeek, `openai/*` to OpenAI, `google/*` to the
AI Studio endpoint, and the catch-all to nous/openrouter.

Each provider also carries a `provider/auto` alias pinned to its
curated best model — `z-ai/auto` to glm-5.4, `mistralai/auto` to
Mistral 5 Flash, `qwen/auto` to the halogen qwen4, `deepseek/auto` to
deepseek-flash, `google/auto` to gemini-4-carbon, `openai/auto` to
gpt-6.2-sol, `meta/auto` to muse-wonder-1.0, `nvidia/auto` to
nemotron-3.5-super-vl and `albert/auto` to gpt-oss-120b — re-pointed
when the curation moves.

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
- `vpa.yaml` targets the StatefulSet (`updateMode: InPlace`).
- The router container requests 32Gi, sized from the removed 27B path's
  resident set: 20.5 GiB of UD-Q6_K weights, the 1.9 GiB DFlash2
  Q8_0 drafter, and the 8.5 GiB q8_0 KV of the 262144-token context (16
  of the 65 layers carry KV, `full_attention_interval = 4`). One model
  is resident at a time (`LLAMA_ARG_MODELS_MAX=1`); the 8.8 GiB
  embedding path fits well under it.
