# Copyparty

Multi-protocol file server: a single-replica StatefulSet serving HTTP on :3923,
with FTP/FTPS/SFTP layered on via components. Config comes from a ConfigMap
(`config.conf`) plus the 512Mi `config` volumeClaimTemplate; the nishir
overlay mounts the media/share PVCs (archives, movies, music, ...) under
/data. The NetworkPolicy is a deny-all with no ingress; tailnet exposure is
the EnvoyProxy LoadBalancer service, with FTP data on ports 12000-12058.

Auth is anonymous-first: the catch-alls strip `X-WEBAUTH-USER`/`X-Id-Token`,
while the OIDC-gated `copyparty-sso` route (Envoy
session cookie or `/?h`) is where the gateway mints identity for members.

## Layout

- `base/` — sts.yaml (:3923), svc.yaml (http), httproute.yaml, tcproute.yaml,
  netpol.yaml, vpa.yaml; config is the 512Mi `config` VCT in sts.yaml.
- `components/ftp/` — ClusterIP Service `ftp` (21 + 12000-12058) and STS port
  patch.
- `components/ftps/`, `components/sftp/`, `components/tls/`, and
  `components/zeroconf/` — optional protocol/TLS/zeroconf patches.
- `components/oidc/` — `copyparty-sso` HTTPRoute, Authelia OIDC and JWT
  SecurityPolicy, identity headers, and client Secret name reference.
- `overlays/nishir/` — cluster CA cert, all components, data PVC mounts.
- `overlays/nishir-tailnet/` — Tailscale LB Gateway, config from
  `copyparty/config.conf`.
