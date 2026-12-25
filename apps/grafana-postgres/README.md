# grafana-postgres

PostgreSQL backing grafana (postgres:19, port :5432) so grafana can move off
SQLite and run HA. Credentials come from the `grafana-postgres-env` basic-auth
Secret (POSTGRES_DB/USER/PASSWORD); data sits on the 512Mi `data`
volumeClaimTemplate. Only the grafana pods may connect (NetworkPolicy).
