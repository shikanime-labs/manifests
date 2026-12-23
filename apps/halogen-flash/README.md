# halogen-flash

[peonist-ai halogen-flash-server](https://github.com/peonist-ai/halogen-flash-server)
serving `qwen/qwen4-35b-a3b` (Qwen4-35B-A3B, checkpoint
`peonist-ai/halogen-qwen4-35b-a3b-ht4`, served model id
`halogen-qwen4-35b-a3b`) as a single-node Strix Halo replacement for the
llama.cpp RPC pair. Adopted from the live evaluation in
[shikanime-labs/manifests#2701](https://github.com/shikanime-labs/manifests/issues/2701).

Co-tenanted: the checkpoint pins locked RAM plus a halved KV pool on a 128 GB
Halo node it shares with llama-cpp and the fleet's small workloads
(Qwen4-35B-A3B at HALOGEN_KV_SLOTS=16 / KV_POOL_POSITIONS=2097152 / KV8=1:
18.0 GiB weights + ~28.3 GiB KV pool + 5.7 GiB working memory = ~52 GiB at
boot and ~58 GiB under load, under the 88Gi lock budget). HALOGEN_CTX=1048576
matches the 1M context the gateway advertises for qwen4-35b-a3b and
z-ai/glm-5.4; the checkpoint supports 1M natively, no YaRN. The
2097152-position pool holds ~1.5 full 1M conversations per pod plus smaller
requests, upstream's co-tenancy shape at HALOGEN_MAX_TOK=16384 (#4069).
Cutover complete: the route sends `qwen/qwen4-35b-a3b` here and the gateway's
`shikanime/auto` alias falls back to this server after z-ai, Mistral and
Albert, with the nous and openrouter deepseek tiers as the last resort, and
the llama.cpp RPC pair (`apps/llama-cpp-rpc-head/`,
`apps/llama-cpp-rpc-worker/`) is removed.

The 88Gi memory request is that locked-RAM budget, not an estimate of RSS. Do
not trim it on the boot ledger alone: it is what reserves the Halo node's memory
for the lock, and evicting one replica to schedule it back requires that much
request headroom on a single node — two nodes must be nearly empty at once for
both replicas to land after any churn. Qwen4-35B-A3B boots far under it; lowering
the request is a separate change with its own node-budget proof.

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
