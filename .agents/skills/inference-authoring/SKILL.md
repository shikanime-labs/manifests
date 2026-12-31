---
name: inference-authoring
description: Use when adding or changing a model, a provider, a router alias, a Lua filter or a GPU server behind the inference gateway of this repo.
version: 0.1.0
author: Automata
license: Apache-2.0
platforms: [linux, macos]
metadata:
  hermes:
    tags: [envoy-ai-gateway, inference, llm, lua, gpu, nishir]
    related_skills:
      - llama-cpp-authoring
      - secrets-authoring
      - exposure-authoring
---

# Inference Gateway

One address, `https://inference.i.shikanime.studio/v1`, serves every model.
Envoy AI Gateway picks the provider from the header `x-ai-eg-model`, which it
fills from the `model` field.

| File in `apps/inference` | Holds |
| --- | --- |
| `base/aigatewayroute.yaml` | Models, and the order of providers for each |
| `base/backend.yaml` | Host name of each provider |
| `base/aiservicebackend.yaml` | API shape and path prefix of each provider |
| `base/backendsecuritypolicy.yaml` | Which key goes to which provider |
| `components/normalize` | Lua filters that fix each provider's oddities |
| `components/mcp` | MCP servers behind the same address |
| `overlays/nishir/<provider>-key` | Encrypted keys |

The local servers are `apps/gufo` (chat), `apps/llama-cpp` (embeddings) and
`apps/whisper-cpp` (speech). Each brings its own backend in
`components/inference`.

## Model names

- `shikanime/flash-auto`: the default for every caller. Cheap.
- `shikanime/pro-auto`: hard work only.
- `shikanime/free-auto`: free models only.
- `<vendor>/<model>-latest`: one model family. Use it only for a stated reason.
- A `:vision` suffix on a router keeps only models that accept images. Hermes uses
  these names. Check the image input of a model before you add it to one.
- A `:premium` suffix keeps a provider that is skipped at its expensive hours.

The order of providers in the routers is the maintainer's choice. Ask before
changing it.

## Change the version of a model

Change `modelNameOverride` for each provider in the rule. The same model has a
different name at each provider: look it up in the provider's model list. Never
guess it. Search the old name in the whole repository afterwards.

## Add a provider

1. Add one entry in `backend.yaml`, `aiservicebackend.yaml` and
   `backendsecuritypolicy.yaml`. Copy a provider with the same API.
2. Add the encrypted key directory and its `secretGenerator` entry.
3. Add it to the route rules with the next free `priority`.
4. Add its Lua filter, and add that filter to every matching patch in
   `envoypatchpolicy.yaml`. There is one patch for each route rule, named
   `httproute/<namespace>/<route>/rule/<index>`.

## Add or reorder a route rule

The patches name rules by index. A rule inserted in the middle shifts every
index after it, and filters then run on the wrong providers. Add new rules at
the end of their route, or renumber all patches of that route. Compare the two
files by eye before you commit.

## Add an MCP server

Clients reach every MCP server through this gateway at `/mcp/<name>`.

1. Deploy the server as its own app. Copy `apps/honcho-mcp` for one without a
   login or `apps/grafana-mcp` for one with a token. Pin the image by version
   and digest. Get both from the registry, or stop and ask: never commit a
   placeholder.
2. Add a `Backend` in `components/mcp/backend.yaml` with the full cluster name
   and port.
3. Add an `MCPRoute` in `components/mcp/mcproute.yaml`. `path` is what clients
   call. Set `path` on the `backendRef` only when the server doesn't answer on
   `/mcp`.
4. Allow the gateway in the network policy of the server, and the server in
   the network policy of the app it talks to.
5. Add the Flux Kustomization in `clusters/<cluster>/overlays/tailnet/ks.yaml`.
   It depends on the app that the server talks to.

## Keep these settings

- `timeouts.request: 0s` on every rule. Without it the gateway cuts long
  answers after 60 seconds.
- No consistent-hash load balancing on a route with a fallback: retries would
  stay on the first provider.
- Providers are tried by `priority`. Priorities between two entries of the
  same provider are ignored.
- Fallback happens for the statuses listed in `base/backendtrafficpolicy.yaml`
  (402, 429 and the 5xx ones). Other 4xx answers go back to the caller, unless
  a filter turns them into one of those.
- Lua filters run in the cluster, before Envoy decides on a retry. A filter
  that answers by itself there is not retried.

## GPU servers

Copy `apps/whisper-cpp/components/gpu`. Claim a whole GPU with a
`ResourceClaimTemplate` named `<app>-gpu`, set
`priorityClassName: inference-critical`, and never set `privileged`. Use the
strategy `Recreate`: two pods can't share the GPU.

The Strix Halo nodes carry the taint `shikanime.studio/inference`. Only
`apps/gufo` and node services tolerate it. A new DaemonSet that must run on
every node needs that toleration.

## Test

```bash
curl -sS https://inference.i.shikanime.studio/v1/chat/completions \
  -H "Authorization: Bearer $INFERENCE_API_KEY" \
  -H 'Content-Type: application/json' \
  -d '{"model":"<name>","messages":[{"role":"user","content":"Say ok"}]}'
```

Test each changed name once, with and without `"stream": true`. A paid call
costs money: use one short prompt.

A short outage of inference is acceptable. A change that also touches storage
or a database is not covered by that.

## Pitfalls

- **A bare request can answer 000 or 404 while the gateway works.** Always send
  a real path, a key and a model name.
- **A wrong model name at one provider hides behind the fallback.** The answer
  still comes, from the next provider. Read the access log.
- **A new provider needs its key before its route.** Otherwise each request
  first fails there.

## Verification

Every changed model answers, the answer comes from the first provider in the
access log, and `kubectl -n shikanime-automata get envoypatchpolicy` shows the
patch as `Programmed`.
