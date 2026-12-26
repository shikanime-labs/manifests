# synapse-postgres

PostgreSQL backing synapse (postgres:19, port :5432) so synapse can move off
SQLite. It is created with UTF-8 and the C locale, which synapse requires.
Credentials come from the `synapse-postgres-env` basic-auth Secret (database,
username, password); data sits on the 32Gi `data` volumeClaimTemplate. Only the
synapse pod may connect (NetworkPolicy).
