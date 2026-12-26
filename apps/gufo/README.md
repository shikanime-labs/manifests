# gufo

The [Gufo runtime](https://github.com/gufo-org/toolboxes) serving
`qwen4-35b-a3b` (Gufo model id `qwen4-35b-a3b-q4`, served model id
`halogen-qwen4-35b-a3b`) as a single-node Strix Halo replacement for the
peonist-ai halogen-flash-server. Adopted from the live gate evaluation
([#4161](https://github.com/shikanime-labs/manifests/issues/4161)) for
[#4162](https://github.com/shikanime-labs/manifests/issues/4162).

One Strix Halo node hosts one full-shape gufo server and zero halogen
replicas: the cutover is a node ownership switch, not co-tenancy. 16
sessions at 262144 context equal 4194304 shared positions, one-to-one
with the halogen KV pool. Gufo reports `context_length` 262144, where
halogen advertised 1M; the gateway still advertises 1M for qwen4-35b-a3b,
but a client that asks gufo for more than 262143 prompt tokens is refused.
A 16x1M stretch does not fit one node (31.0 GiB per session vs 94.3 GiB
available).

The 60Gi memory request covers the session state pool and page cache for
the model reads. It is not an estimate of RSS: the runtime maps the
weights with GTT pages that carry no memcg charge, so the request is the
only thing that reserves this memory. Node `MemAvailable` sits at 75-76
GiB while serving.

Weights are preloaded into the `models` local-path PVC by the cutover job
(36.2 GB split GGUF + mmproj-BF16 vision + DFlash2-Q4_K_M drafter); it is
mounted at gufo's default data path `/home/gufo/.local/share/gufo/models`,
and the container runs as the image's `gufo` user, so no `GUFO_MODELS_DIR`
is needed and the server boots without a network download. The
`cache-prompt` and `cache-huggingface` claims mount at gufo's default cache
paths `/home/gufo/.cache` and `/home/gufo/.cache/huggingface`.

## Layout

- `base/` — StatefulSet (2 replicas, one pod per Strix Halo node via
  `podAntiAffinity` on `kubernetes.io/hostname`), Service + headless
  Service, Envoy `Backend`/`AIServiceBackend`, VPA.
- `components/monitoring/` — VMServiceScrape on `/metrics` (60s), VMRule
  re-keyed to `gufo_*` series, Grafana dashboard from
  `dashboards/v0.4.47` `gufo.json`, vmagent netpol ingress.
- `overlays/nishir/` — monitoring component, gateway netpol.
- `overlays/nishir-tailnet/` — hostname appends + five-key label set.

## Routing

Shared session state gives one 262144-token context per slot, and an agent
conversation is one long prompt, so a turn that lands on the other replica
restarts from scratch. The gateway hash-rings the pod endpoints on
`x-session-id` (`backendtrafficpolicy.yaml`): every turn carrying the
header stays on one replica, requests without it balance normally. hermes
ships the value per conversation (`session_affinity_header`).

Prefill state lives on the cache volume (`/home/gufo/.cache`), so a
conversation survives a pod roll instead of re-prefilling from scratch.

The engine serves Prometheus `gufo_*` series (`gufo_request_*`,
`gufo_shared_state_*`, `gufo_device_lost_total`) on its published API port
(`:8731/metrics`); `/health` and `/ready` drive the probes on the same
port.
