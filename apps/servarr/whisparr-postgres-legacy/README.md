# whisparr-postgres

PostgreSQL backing whisparr (postgres:19, port :5432) so whisparr can move off
SQLite. Credentials come from the `whisparr-postgres-env` basic-auth Secret
(POSTGRES_DB/USER/PASSWORD); `init.sql` adds the `whisparr-log` database for its
event log. Data sits on the 2Gi `data` volumeClaimTemplate. Only the whisparr pod
may connect (NetworkPolicy).
