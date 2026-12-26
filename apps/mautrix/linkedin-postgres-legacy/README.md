# mautrix-linkedin-postgres

PostgreSQL backing mautrix-linkedin (postgres:19, port :5432) so the bridge
can move off SQLite. Credentials come from the
`mautrix-linkedin-postgres-env` basic-auth Secret (POSTGRES_DB/USER/PASSWORD);
data sits on the 1Gi `data` volumeClaimTemplate. Only the mautrix-linkedin
pod may connect (NetworkPolicy).
