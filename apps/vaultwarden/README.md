# Vaultwarden

Bitwarden-compatible password manager: a two-replica Deployment serving HTTPS
with env from the SOPS-encrypted `vaultwarden-env` Secret. The database is
`apps/vaultwarden-postgres`. Both replicas sign tokens with the key in the
`vaultwarden-rsa-key` Secret, and share attachments and Sends on the
`vaultwarden-uploads` PVC (512Mi, ReadWriteMany).

`/data` is an `emptyDir`, so settings saved in the admin page reach one replica
and are lost when it restarts. Change them in `vaultwarden-env` instead.

## Layout

- `base/` — Deployment, HTTPRoute, PVC, Service, VPA.
- `components/postgres/` — Postgres credentials from
  `vaultwarden-postgres-app`, a verify-full `DATABASE_URL`, and TLS from
  `vaultwarden-postgres-tls`.
- `components/tls/` — serves HTTPS from the `vaultwarden-tls` certificate.
- `overlays/nishir/` — certificate, Gateway, BackendTLSPolicy and the
  `vaultwarden-env` and `vaultwarden-rsa-key` Secrets.
- `overlays/nishir-tailnet/` — Tailscale GatewayClass, EnvoyProxy and hostnames.
