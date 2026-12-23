# metatube-postgres

PostgreSQL shared by the metatube replicas (postgres:19, port :5432).
Credentials come from the `metatube-postgres-env` basic-auth Secret
(POSTGRES_DB/USER/PASSWORD); data sits on the 512Mi `data` volumeClaimTemplate.
Only the metatube pods may connect (NetworkPolicy).
