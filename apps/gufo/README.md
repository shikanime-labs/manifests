# gufo

[Gufo](https://github.com/gufo-org/gufo) serving Mistral 5 Nano
(`nemochonk-nano-95b-a7b-q4`, Unsloth's `UD-Q4_K_XL` GGUF of
NemoChonk-Nano-95B-A7B-Preview, served as `nemochonk-nano-95b-a7b`) on the two
Strix Halo nodes. It replaces halogen-flash.

The model comes with its MTP layer for speculative decoding and its vision
projector. The weights are under the
[Mistral 5 Ecosystem Open Weight License](https://huggingface.co/mistralai/NemoChonk-Nano-95B-A7B-Preview/blob/main/LICENSE.md).

## Memory

Estimates from Gufo 0.45.0's documentation and source:

| Part                                         | Size    |
| -------------------------------------------- | ------- |
| Weights, MTP layer and vision projector      | ~58 GiB |
| 4 full sessions, 11,520 bytes a token        | ~45 GiB |
| Prompt cache in RAM (`--cache-ram-bytes`)    | 16 GiB  |
| Scratch for long prompts, released when idle | ~10 GiB |

Measured on 2026-12-26 with idle sessions: 69.7 GiB of GPU memory on each node,
with 47 GiB (kushira) and 45 GiB (sashina) still available. Full sessions have
not been measured.

`--context` is not set, so Gufo takes the model's own context, 1,048,576 tokens
for this one, and follows a model change. Longer prompts are refused with a 400.
Four full sessions may not fit beside the rest: Gufo then shares the memory
between them, and requests that don't fit wait. Session memory is mapped as it
is written, so shorter conversations take less.

The kernel doesn't charge GPU pages to Gufo's cgroup, so Kubernetes can't see
them. The memory request covers only what the cgroup does count: 16Gi, for a
highest working set of 14.9 GiB (2026-12-26 and 27, both nodes). The GPU held
another 82 to 85 GiB at that time.

The `shikanime.studio/inference` taint keeps that GPU memory free. Feature
discovery sets it on the Strix Halo nodes
(`configs/node-feature-discovery/overlays/nishir/`), and only inference and the
services every node needs tolerate it. Don't remove the taint without raising
the request again: the scheduler would fill the nodes on top of Gufo.

## Storage

The first start downloads about 60 GB into the `models` claim, at the revision
that Gufo pins, and checks every file. The `cache` claim holds the prompt cache
(256 GiB at most), so a conversation survives a restart. Both are mounted at the
image user's default paths.

The cache limit is larger than the claim's 128Gi. local-path doesn't enforce
claim sizes, and a StatefulSet's claim templates can't be changed in place, so
check the node's free disk space before raising the limit. At 64 GiB, prompts
already in use filled the cache, and Gufo evicted new ones within seconds.

## Layout

- `base/` — StatefulSet (2 replicas, one pod per Strix Halo node via
  `podAntiAffinity` on `kubernetes.io/hostname`), Service + headless Service,
  VPA.
- `components/gpu/` — ResourceClaim for one whole AMD GPU per pod, through AMD's
  DRA driver.
- `components/inference/` — Envoy `Backend`, `AIServiceBackend`, and the
  `HTTPRoute` and `BackendTrafficPolicy` of Gufo's own gateway.
- `components/monitoring/` — VMServiceScrape on `/metrics` (60s), VMRule and
  vmagent netpol ingress. Its panels are on the Inference dashboard.
- `components/sort-arguments/` — `EnvoyPatchPolicy` with the Lua filter that keeps
  tool call arguments in one order, on Gufo's own gateway.
- `overlays/nishir/` — all components, `Gateway`, gateway netpol.
- `overlays/nishir-tailnet/` — `EnvoyProxy`, `GatewayClass`, five-key label set.

## Routing

`mistralai/mistral-nano-latest` goes here first, then to Mistral, nous and
openrouter, which serve the same model. `shikanime/flash-auto` and
`shikanime/pro-auto` fall back here after GLM and Mistral 5 Flash,
`shikanime/free-auto` after the free models of OpenRouter, and
`shikanime/mesh-auto` after the workstations of `nishir-mesh`.

Each replica holds its own prompt cache, so Gufo has its own gateway, which
hashes `x-session-id` over the replicas (`backendtrafficpolicy.yaml`): every
turn carrying the header stays on one replica, requests without it balance
normally. hermes ships the value per conversation (`session_affinity_header`).
The inference gateway sees that gateway as one provider. Hashing there instead
would stop its fallback, because Envoy's hash picks the provider again on every
retry.

A replica whose 4 sessions are all busy queues up to 16 more requests, Gufo's
default, then answers 429. A queued request stays on its replica, even when the
other one frees up first. After a 429, Gufo's gateway tries the other replica.
When both queues are full it keeps retrying for about 30 seconds, before the
inference gateway goes on to the next provider. After its first two tries, a
request with `x-session-id` keeps asking the same replica, because its hash
doesn't change.

Envoy AI Gateway 1.3.0 converts Anthropic requests to OpenAI's format and writes
the arguments of past tool calls in random key order, so the prompt changed on
every turn and Gufo read it again. `components/sort-arguments/` sorts the keys
of requests that carry `anthropic-version`. Other clients keep their own order,
which is stable. Drop the component once the AI gateway keeps the order.
