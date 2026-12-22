# hermes-agent

Hermes agent container serving two roles from one gateway process on
port 8644: the automata brain (A2A, webhooks, matrix, discord) and the
normalized provider gateway behind the Envoy AI Gateway — the
api_server platform with direct_model_requests forwards chat requests
straight to the providers and halogen, stripping replayed
reasoning_content and owning the -latest provider chains.

Cluster-internal only: inference.i.shikanime.studio is the sole
entrypoint once the inference cutover routes -latest entrypoints to
the hermes-agent Service; no gateway of its own until then.

Image built by shikanime-labs/machines skaffold from
pkgs/hermes-agent-oci-image.
