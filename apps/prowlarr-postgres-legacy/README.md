# prowlarr-postgres

PostgreSQL backing prowlarr (postgres:19, port :5432) so prowlarr can move off
SQLite. Credentials come from the `prowlarr-postgres-env` basic-auth Secret
(POSTGRES_DB/USER/PASSWORD); `init.sql` adds the `prowlarr-log` database for its
event log. Data sits on the 2Gi `data` volumeClaimTemplate. Only the prowlarr
pod may connect (NetworkPolicy).
