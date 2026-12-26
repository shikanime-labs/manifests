# bazarr-postgres

PostgreSQL backing bazarr (postgres:19, port :5432) so bazarr can move off
SQLite. Credentials come from the `bazarr-postgres-env` basic-auth Secret
(POSTGRES_DB/USER/PASSWORD); data sits on the 512Mi `data` volumeClaimTemplate.
Only the bazarr pod may connect (NetworkPolicy).
