# seerr-postgres

PostgreSQL backing seerr (postgres:19, port :5432) so seerr can move off SQLite.
Credentials come from the `seerr-postgres-env` basic-auth Secret
(POSTGRES_DB/USER/PASSWORD); data sits on the 512Mi `data` volumeClaimTemplate.
Only the seerr pod may connect (NetworkPolicy).
