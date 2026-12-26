# radarr-postgres

PostgreSQL backing radarr (postgres:19, port :5432) so radarr can move off
SQLite. Credentials come from the `radarr-postgres-env` basic-auth Secret
(POSTGRES_DB/USER/PASSWORD); `init.sql` adds the `radarr-log` database for its
event log. Data sits on the 2Gi `data` volumeClaimTemplate. Only the radarr pod
may connect (NetworkPolicy).
