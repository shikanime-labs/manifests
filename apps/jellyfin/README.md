# jellyfin

Jellyfin media server (jellyfin/jellyfin 10.11.11) exposing HTTP :8096 and UDP
:7359 discovery; the Service (ClientIP affinity) fronts :8096. Config lives on
the 32Gi `config` VCT at longhorn-standard with a second 16Gi `cache` VCT at
local-path, and the NetworkPolicy admits the servarr family (bazarr, lidarr,
maintainerr, radarr, seerr, sonarr, whisparr) on http.

## Layout

- `base/` — StatefulSet, Service, HTTPRoute, NetworkPolicy, VPA.
- `components/gpu/` — /dev/dri hostPath, privileged, render/media groups.
- `components/ldap/` — LDAP-Auth plugin config from the `jellyfin-ldap` Secret.
- `components/tls/` — PKCS12 keystore from the nishir CA, HTTPS :8920, probes
  switch to https.
- `overlays/nishir/` — TLS/ldap/gpu components, media PVCs (movies, music,
  shows, sukebe-*, timeline), UM880 Radeon 780M (pci-0300_1002)
  preferred with Intel iGPU (pci-0300_8086) fallback (ffmpeg VAAPI works on
  both), never Strix Halo (pci-0380_1002), SOPS secrets.
- `overlays/nishir-tailnet/` — Tailscale EnvoyProxy LB + GatewayClass, HTTPRoute
  hostname appends, published URL jellyfin-gateway.taila659a.ts.net.
