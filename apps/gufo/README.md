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
| 8 full sessions, 11,520 bytes a token        | ~23 GiB |
| Prompt cache in RAM (`--cache-ram-bytes`)    | 16 GiB  |
| Scratch for long prompts, released when idle | ~10 GiB |

Measured on 2026-12-26 with idle sessions: 69.7 GiB of GPU memory on each node,
with 47 GiB (kushira) and 45 GiB (sashina) still available. Eight full sessions
have not been measured.

GPU pages carry no memcg charge, so the 112Gi request is the only thing that
reserves this memory. Session memory is mapped as it is written. Above
`--context`, a prompt is refused with a 400.

## Storage

The first start downloads about 60 GB into the `models` claim, at the revision
that Gufo pins, and checks every file. The `cache` claim holds the prompt cache
(64 GiB at most), so a conversation survives a restart. Both are mounted at the
image user's default paths.

## Layout

- `base/` — StatefulSet (2 replicas, one pod per Strix Halo node via
  `podAntiAffinity` on `kubernetes.io/hostname`), Service + headless Service,
  VPA.
- `components/inference/` — Envoy `Backend`, `AIServiceBackend` and a Service
  per replica.
- `components/monitoring/` — VMServiceScrape on `/metrics` (60s), VMRule and
  vmagent netpol ingress. Its panels are on the Inference dashboard.
- `overlays/nishir/` — both components, gateway netpol.
- `overlays/nishir-tailnet/` — five-key label set.

## Routing

`mistralai/mistral-nano-latest` goes here first, then to Mistral, nous and
openrouter, which serve the same model. `shikanime/flash-auto` and
`shikanime/pro-auto` fall back here after GLM and Mistral 5 Flash.

Each replica holds its own prompt cache, so `mistralai/mistral-nano-latest` has
three rules: the last character of `x-session-id` picks the replica, the other
one is the first fallback, and requests without the header balance over both.
Consistent hashing would pick a replica too, but Envoy then never retries on
another provider. hermes ships the value per conversation
(`session_affinity_header`).
