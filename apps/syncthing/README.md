# syncthing

Syncthing file sync (syncthing/syncthing) as a single StatefulSet: web UI
:8384, sync :22000 TCP+UDP, discovery :21027/UDP, all routed through Gateway API
HTTPRoute/TCPRoute/UDPRoute in base. The nishir overlay mounts 17 Longhorn PVCs
(Archives, Downloads, Movies, Music, Sukebe/_, Hermes/_, ...) and fronts the web
UI with a cert-manager certificate served over HTTPS, with a BackendTLSPolicy
for gateway-to-backend TLS.

## Layout

- `base/` — StatefulSet (4Gi `config` volume), Service, HTTPRoutes, TCPRoute,
  UDPRoute, VPA.
- `components/tls/` — serving certificate and HTTPS probes.
- `overlays/nishir/` — Certificate, Gateway, BackendTLSPolicy, tls component, 17
  data volumes.
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, tailnet hostname,
  NetworkPolicy for Envoy.
