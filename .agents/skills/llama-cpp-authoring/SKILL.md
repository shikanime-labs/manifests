---
name: llama-cpp-authoring
description: Use when changing the model, preset or speed settings of the llama.cpp embedding server in apps/llama-cpp.
version: 0.2.0
author: Shikanime Deva, Hermes Agent
license: Apache-2.0
platforms: [linux, macos]
metadata:
  hermes:
    tags: [llama-cpp, embeddings, tuning, inference, nishir]
    related_skills:
      - inference-authoring
      - storage-authoring
---

# llama.cpp Model and Tuning

`apps/llama-cpp` runs one `llama-server` in router mode on one node, with one
whole GPU, and serves `qwen/qwen3-embedding-4b`. Chat models run elsewhere:
see `inference-authoring`. Read `apps/llama-cpp/README.md` first.

## Change the model

Four places must agree. Change them in one PR:

1. The preset section name in `base/llama-cpp-models-preset`. It must equal the
   model name in the route, letter for letter.
2. The `model =` path in that section.
3. The download arguments of the init container `model-prefetch`, in
   `base/sts.yaml`.
4. The route in `apps/inference/base/aigatewayroute.yaml`.

Check the size first: the model and its buffers must fit in the GPU's memory
pool on that one node. An embedding model with another vector size makes the
stored vectors of every caller useless. Ask before such a change.

## Tune

1. Measure on the running server. Use the server's own `print_timing` lines,
   not the client's clock. Drop the first request: it loads the model.
2. Change one key at a time, and keep it only when it helps.
3. Put a key that concerns one model in its preset section. Pod-wide
   `LLAMA_ARG_*` variables concern every model.
4. Test a copy of the server only when a second GPU is free. Otherwise change,
   measure and go back if it is slower.

## Pitfalls

- Preset keys are command-line flags without `--`. A misspelled key does
  nothing and says nothing.
- The context is `c` or `ctx-size`. `batch-size` is something else.
- Set `embeddings = true` in the section of the model, never for the pod: chat
  models then fail.
- Keep `cache-ram = 0`. The prompt cache fills the node's memory.
- Do not move the Hugging Face cache with a variable. The volume is mounted at
  the tool's default path.
- A model file split in parts can have an empty first part. Prefer a single
  file, and check that the server loads it.
- The GPU needs the version override in `components/gpu`. Keep it.

## Verification

`/v1/embeddings` answers through the gateway with the same vector size as
before, and the measured speed is at least the old one.
