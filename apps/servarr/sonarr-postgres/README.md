# sonarr-postgres

PostgreSQL backing sonarr (postgres:19, port :5432) so sonarr can move off
SQLite. Credentials come from the `sonarr-postgres-env` basic-auth Secret
(POSTGRES_DB/USER/PASSWORD); `init.sql` adds the `sonarr-log` database for its
event log. Data sits on the 2Gi `data` volumeClaimTemplate. Only the sonarr pod
may connect (NetworkPolicy).
