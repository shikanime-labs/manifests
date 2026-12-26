# Discord

Mautrix bridge linking Matrix to Discord, running dock.mau.dev/mautrix/discord
as a single-replica StatefulSet. Serves the appservice API on :29334 with
live/ready probes under /_matrix/mau/*. Config, double-puppet, and registration
files are SOPS-encrypted secrets mounted read-only into /data; the same secrets
are projected into synapse's startup-config so the bridge registers as an
appservice. An extra `matrix-discord-media` hostname on the synapse gateway
routes direct Discord media downloads to the bridge.

## Layout

- `base/` — sts.yaml, svc.yaml (http :29334), netpol.yaml (synapse only),
  httproute.yaml, vpa.yaml.
- `overlays/nishir/` — cert.yaml, gateway.yaml, patch-sts.yaml mounting the
  `mautrix-discord` config secret, the shared monitoring component, and
  HTTPRoute hostname patches.
- `overlays/nishir-tailnet/` — `mautrix-discord` secretGenerator for
  config/doublepuppet/registration, envoyproxy.yaml and gatewayclass.yaml
  exposing the Gateway through a tailscale-class Envoy LB at
  `mautrix-discord-gateway.taila659a.ts.net`.
