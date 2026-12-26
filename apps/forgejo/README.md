# forgejo

Git forge (GitHub-Actions-compatible) running the rootless Forgejo image with
`USER_UID`/`USER_GID` set to 1000 and `TZ=Europe/Paris`. Serves HTTP on :80
and SSH on :22 through the single Service `forgejo`; data on the 1Ti `data`
volumeClaimTemplate. The NetworkPolicy admits HTTP and SSH from the
gitea-mirror pods and HTTP only from the monitoring vmagent.

## Layout

- `base/` — sts.yaml (3000/2222) carrying the 1Ti `data` VCT, svc.yaml with
  the single Service `forgejo` on http 80 and ssh 22, httproute.yaml,
  tcproute.yaml, netpol.yaml, vpa.yaml.
- `components/monitoring/` — vmservicescrape for metrics.
- `components/tls/` — serving certs plus https Service port.
- `overlays/nishir/` — cluster CA cert, monitoring/tls components,
  patch-sts.yaml mounting app.ini from the `forgejo-config` Secret.
- `overlays/nishir-tailnet/` — Gateway Envoy service `forgejo` as the
  Tailscale LoadBalancer with tailscale tags `tag:forgejo`, app.ini from
  `forgejo/app.enc.ini`.
