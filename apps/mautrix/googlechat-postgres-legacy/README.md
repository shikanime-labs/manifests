# mautrix-googlechat-postgres

PostgreSQL backing mautrix-googlechat (postgres:19, port :5432) so the bridge
can move off SQLite. Credentials come from the
`mautrix-googlechat-postgres-env` basic-auth Secret (POSTGRES_DB/USER/PASSWORD);
data sits on the 1Gi `data` volumeClaimTemplate. Only the mautrix-googlechat
pod may connect (NetworkPolicy).
