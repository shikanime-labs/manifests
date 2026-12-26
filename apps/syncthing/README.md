# syncthing

Syncthing file sync (syncthing/syncthing 2.2.0) as a single StatefulSet: web UI
:8384, sync :22000 TCP+UDP, discovery :21027/UDP. The Gateway API
HTTPRoute/TCPRoute/UDPRoute in base route :8384 and :22000 only; discovery
stays container-local. The nishir overlay mounts 16 Longhorn PVCs
(Archives, Downloads, Movies, Music, Sukebe/_, Hermes/_, ...) and fronts the web
UI with a cert-manager certificate served over HTTPS, with a BackendTLSPolicy
for gateway-to-backend TLS.

## Layout

- `base/` — StatefulSet, Service (sessionAffinity ClientIP), config PVC, VPA,
  HTTPRoute/TCPRoute/UDPRoute.
- `components/tls/` — patches mounting the `studio-shikanime-i-syncthing-tls`
  secret and switching probes to HTTPS.
- `overlays/nishir/` — namespace, TLS component, cert.yaml with the backend
  Certificate from ClusterIssuer nishir and the gateway Certificate from
  ClusterIssuer studio-shikanime, BackendTLSPolicy, route/PVC patches,
  16 data PVC mounts.
- `overlays/nishir-tailnet/` — GatewayClass + tailscale-class EnvoyProxy,
  netpol admitting envoy-gateway-system on http/sync/sync-udp, hostname
  appends.
