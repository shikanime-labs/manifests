# Meta

Mautrix bridge linking Matrix to Meta Messenger (WhatsApp and Instagram),
running dock.mau.dev/mautrix/meta as a single-replica StatefulSet. Serves the
appservice API on :29319 with live/ready probes under /_matrix/mau/*. Config,
double-puppet, and registration files are SOPS-encrypted secrets mounted
read-only into /data; the same secrets are projected into synapse's
startup-config so the bridge registers as an appservice.

## Layout

- `base/` — sts.yaml, svc.yaml (http :29319), netpol.yaml (synapse only),
  httproute.yaml, vpa.yaml.
- `overlays/nishir/` — cert.yaml, gateway.yaml, patch-sts.yaml mounting the
  `mautrix-meta` config secret, HTTPRoute hostname patches.
- `overlays/nishir-tailnet/` — `mautrix-meta` secretGenerator for
  config/doublepuppet/registration, envoyproxy.yaml and gatewayclass.yaml
  exposing the Gateway through a tailscale-class Envoy LB at
  `mautrix-meta-gateway.taila659a.ts.net`.
