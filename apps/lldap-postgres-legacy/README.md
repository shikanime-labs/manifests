# lldap-postgres

PostgreSQL backing lldap (postgres:19, port :5432) so lldap can move off SQLite
and run HA. Credentials come from the `lldap-postgres-env` basic-auth Secret
(POSTGRES_DB/USER/PASSWORD); data sits on the 512Mi `data` volumeClaimTemplate.
Only the lldap pods may connect (NetworkPolicy).
