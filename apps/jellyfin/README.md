# jellyfin

Jellyfin media server (jellyfin/jellyfin) exposing HTTP :8096 and UDP :7359
discovery; the Service (ClientIP affinity) fronts :8096. Config lives on the
32Gi `config` volume, and the NetworkPolicy admits the servarr family (bazarr,
lidarr, maintainerr, radarr, seerr, sonarr, whisparr) on http.

`/tmp` needs room: Jellyfin copies a photo there before reading it when its path
has non-ASCII characters, and leaves copies behind for a day or two
(<https://github.com/jellyfin/jellyfin/issues/18756>).

## Layout

- `base/` — StatefulSet with an rclone init container that copies the settings,
  Service, HTTPRoutes, NetworkPolicy, VPA.
- `components/gpu/` — a claim on a whole Intel GPU through Intel's DRA driver,
  and `DAC_OVERRIDE` to write to media folders that belong to uid 1000.
- `components/ldap/` — LDAP-Auth plugin config from the `jellyfin-ldap` Secret.
- `components/tls/` — PKCS12 keystore from the nishir CA, HTTPS :8920, probes
  switch to https.
- `overlays/nishir/` — Certificate, Gateway, BackendTLSPolicy, all three
  components, media volumes (movies, music, shows, sukebe-*, timeline), SOPS
  secrets.
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, tailnet hostname.
