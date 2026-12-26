# vaultwarden-postgres

PostgreSQL backing vaultwarden (postgres:19, port :5432) so vaultwarden can move
off SQLite. Credentials come from the `vaultwarden-postgres-env` basic-auth
Secret (POSTGRES_DB/USER/PASSWORD); data sits on the 512Mi `data`
volumeClaimTemplate. Only the vaultwarden pod may connect (NetworkPolicy).
