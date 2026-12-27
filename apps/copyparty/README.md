# copyparty

Multi-protocol file server: a single-replica StatefulSet serving HTTP on :3923,
with FTP/FTPS/SFTP layered on via components. Config comes from a ConfigMap
(`config.conf`) plus a 512Mi config PVC; the nishir overlay mounts the
media/share PVCs (archives, movies, music, ...) under /data. The NetworkPolicy
admits no other pod: clients come in through the Gateway.

Auth is anonymous-first: the catch-alls strip `X-WEBAUTH-USER`/`X-Id-Token`,
while the OIDC-gated `copyparty-sso` route (Envoy
session cookie or `/?h`) is where the gateway mints identity for members.

## Layout

- `base/` — StatefulSet (:3923, 512Mi `config` volume), Service, HTTPRoutes,
  NetworkPolicy, VPA.
- `components/ftp/` — Service `ftp` (21, data 12000-12058) and its TCPRoutes.
- `components/ftps/`, `components/sftp/` — ports 990 and 22 on that Service,
  with their TCPRoutes.
- `components/oidc/` — sign-in with Authelia at the gateway (SecurityPolicy) and
  its callback route.
- `components/tls/` — serving certificate on the web port.
- `components/zeroconf/` — ports 5353 and 1900 for local discovery.
- `overlays/nishir/` — Certificate, Gateway, all components, data volumes, node
  affinity.
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, tailnet hostname, and
  the settings from `copyparty/config.conf`.
