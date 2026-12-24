# halogen-flash

[peonist-ai halogen-flash-server](https://github.com/peonist-ai/halogen-flash-server)
serving `qwen/qwen4-35b-a3b` (Qwen4-35B-A3B, checkpoint
`peonist-ai/halogen-qwen4-35b-a3b-ht4`, served model id
`halogen-qwen4-35b-a3b`) as a single-node Strix Halo replacement for the
llama.cpp RPC pair. Adopted from the live evaluation in
[shikanime-labs/manifests#2701](https://github.com/shikanime-labs/manifests/issues/2701).

Co-tenanted: the checkpoint pins locked RAM plus the KV pool on a 128 GB Halo
node it shares with the fleet's small workloads (Qwen4-35B-A3B at
HALOGEN_KV_SLOTS=16 / KV_POOL_POSITIONS=4194304 / KV8=1: 18.0 GiB weights +
~56.6 GiB KV pool + 5.7 GiB working memory = ~80 GiB at boot and ~86 GiB under
load, under the 112Gi request). HALOGEN_CTX=1048576 matches the 1M context the
gateway advertises for qwen4-35b-a3b and z-ai/glm-5.4; the checkpoint supports
1M natively, no YaRN. The 4194304-position pool holds ~3 full 1M conversations
per pod plus smaller requests. This size stalled kushira on 2026-12-22 while
llama-cpp shared the node (#4069). llama-cpp now runs on the UM880 nodes, and
the 112Gi request keeps other large pods off.
Cutover complete: the route sends `qwen/qwen4-35b-a3b` here and the gateway's
`shikanime/auto` alias falls back to this server after z-ai, Mistral and
Albert, with the nous and openrouter deepseek tiers as the last resort, and
the llama.cpp RPC pair (`apps/llama-cpp-rpc-head/`,
`apps/llama-cpp-rpc-worker/`) is removed.

The 112Gi memory request covers the ~86 GiB footprint under load plus ~26 GiB
of page cache, enough for the whole 19.1 GiB lookup table, which the engine
reads from disk. At 96Gi, page faults passed 16,000/s on kushira on 2026-12-24;
issue #4069 aims for under 1,000/s. The request is not an estimate of RSS: GTT
pages carry no memcg charge, so it is the only thing that reserves this memory.
It leaves about 6 GiB of requests per node for DaemonSets, Longhorn and other
small pods. halogen-flash's higher priority evicts what no longer fits.

Weights are fetched on first boot by the entrypoint (`HALOGEN_DOWNLOAD` +
`HALOGEN_CHECKPOINT=/models/qwen4-35b-a3b-ht4.hgn`) into the local-path
PVC: 37.1 GiB (checkpoint, lookup table, vision tower, tokenizer) in about 5.5
minutes at ~110 MB/s. The `models` volume is mounted with
`subPath: peonist-ai/halogen-qwen4-35b-a3b-ht4`, so the container's `/models`
is that directory on the PVC. Every checkpoint gets its own `owner/repo`-named
subdirectory at the PVC root — the path equals `HALOGEN_DOWNLOAD` — so a
future swap or revert is a subPath + checkpoint change with no re-download.

## Layout

- `base/` — StatefulSet (2 replicas, one pod per Strix Halo node via
  `podAntiAffinity` on `kubernetes.io/hostname`), Service + headless
  Service, Envoy `Backend`/`AIServiceBackend`, VPA.
- `components/monitoring/` — VMServiceScrape on `/metrics` (60s), a
  `HalogenFlashDown` VMRule, vmagent netpol ingress.
- `overlays/nishir/` — monitoring component, gateway netpol.
- `overlays/nishir-tailnet/` — hostname appends + five-key label set.

## Routing

Each replica holds its own prompt cache, and an agent conversation is one
long prompt, so a turn that lands on the other replica re-reads the whole
history. The gateway hash-rings the pod endpoints on `x-sks-session-id`
(`backendtrafficpolicy.yaml`): every turn carrying the header stays on one
replica, requests without it balance normally. hermes ships the value per
conversation (`session_affinity_header`).

The prompt cache also persists to disk (`HALOGEN_CACHE_DIR=/cache`, the
default path from upstream's configuration docs, on the dedicated
`cache-prompt` local-path PVC, LRU-bounded by `HALOGEN_CACHE_DISK_GIB`
at its 64 GiB default), so a conversation survives a pod roll and is
restored byte-identical on its next turn instead of re-prefilling from
scratch (#3893, #3896).

`HALOGEN_NGRAM_PREWARM=1` reads the model's lookup table into the page
cache once at startup (background, lowest priority, capped to free memory
less 4 GiB), so first prompts after a restart prefill at full speed and
the KV pool stops evicting the table's pages (#3900).

The engine serves Prometheus `llamacpp:*` series on its published API port
(`:8731/metrics`); the engine port `:8730` is loopback-only.
