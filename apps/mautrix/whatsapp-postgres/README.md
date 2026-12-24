# mautrix-whatsapp-postgres

PostgreSQL backing mautrix-whatsapp (postgres:19, port :5432) so the bridge can move
off SQLite. Credentials come from the `mautrix-whatsapp-postgres-env` basic-auth
Secret (POSTGRES_DB/USER/PASSWORD); data sits on the 1Gi `data`
volumeClaimTemplate. Only the mautrix-whatsapp pod may connect (NetworkPolicy).
