# forgejo

Git forge (GitHub-Actions-compatible) running the rootless Forgejo image with
`USER_UID`/`USER_GID` set to 1000 and `TZ=Europe/Paris`. The `forgejo` Service
has HTTP on :80, HTTPS on :443 and SSH on :22; data is on the 1Ti `data` volume,
and the database is in `forgejo-postgres`. The NetworkPolicy admits HTTP/SSH
from the gitea-mirror pods and the monitoring vmagent.

## Layout

- `base/` — StatefulSet (3000/2222, `app.ini` from the `forgejo-config` Secret),
  Service, HTTPRoutes, TCPRoute for SSH, NetworkPolicy, VPA.
- `components/monitoring/` — scrape, alerts, NetworkPolicy for vmagent.
- `components/postgres/` — the database in `forgejo-postgres` over TLS, login
  from the `forgejo-postgres-app` Secret.
- `components/tls/` — serving certificate and the HTTPS port.
- `overlays/nishir/` — Certificate, Gateway, BackendTLSPolicy, all three
  components, and a patch that pins the pod to nalsha, where the only replica of
  its volume lives.
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, tailnet hostname, and
  `forgejo-config` from `forgejo/app.enc.ini`.
