# Jellyfin

Jellyfin media server (jellyfin/jellyfin 10.11.11) exposing HTTP :8096 and UDP
:7359 discovery; the Service (ClientIP affinity) fronts :8096. Config lives on
the 32Gi `config` VCT at longhorn-standard with a second 16Gi `cache` VCT at
local-path, and the NetworkPolicy admits the servarr family (bazarr, lidarr,
maintainerr, radarr, seerr, sonarr, whisparr) on http.

## Layout

- `base/` — StatefulSet, Service, PVC, NetworkPolicy, VPA.
- `components/gpu/` — a claim on a whole Intel GPU through Intel's DRA
  driver, and `DAC_OVERRIDE` to write to media folders that belong to uid 1000.
- `components/ldap/` — LDAP-Auth plugin config from the `jellyfin-ldap` Secret.
- `components/tls/` — PKCS12 keystore from the nishir CA, HTTPS :8920, probes
  switch to https.
- `overlays/nishir/` — TLS/ldap/gpu components, media PVCs (movies, music,
  shows, sukebe-*, timeline), SOPS secrets.
- `overlays/nishir-tailnet/` — Tailscale Ingress (defaultBackend https), netpol
  for tailscale-system/vmagent, published URL jellyfin-gateway.taila659a.ts.net.
