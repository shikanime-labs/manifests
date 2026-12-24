# mautrix-signal-postgres

PostgreSQL backing mautrix-signal (postgres:19, port :5432) so the bridge
can move off SQLite. Credentials come from the
`mautrix-signal-postgres-env` basic-auth Secret (POSTGRES_DB/USER/PASSWORD);
data sits on the 1Gi `data` volumeClaimTemplate. Only the mautrix-signal
pod may connect (NetworkPolicy).
