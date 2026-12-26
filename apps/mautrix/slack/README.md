# Slack

Mautrix bridge linking Matrix to Slack, running dock.mau.dev/mautrix/slack as a
single-replica StatefulSet. Serves the appservice API on :29335 with live/ready
probes under /_matrix/mau/*. Config, double-puppet, and registration files are
SOPS-encrypted secrets mounted read-only into /data; the same secrets are
projected into synapse's startup-config so the bridge registers as an
appservice.

## Layout

- `base/` — sts.yaml, svc.yaml (http :29335), netpol.yaml (synapse only),
  httproute.yaml, vpa.yaml.
- `overlays/nishir/` — cert.yaml, gateway.yaml, patch-sts.yaml mounting the
  `mautrix-slack` config secret, HTTPRoute hostname patches.
- `overlays/nishir-tailnet/` — `mautrix-slack` secretGenerator for
  config/doublepuppet/registration, envoyproxy.yaml and gatewayclass.yaml
  exposing the Gateway through a tailscale-class Envoy LB at
  `mautrix-slack-gateway.taila659a.ts.net`.
