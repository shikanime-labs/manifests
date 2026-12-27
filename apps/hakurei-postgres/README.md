# hakurei-postgres

CloudNativePG cluster for [hakurei](../hakurei), in the `hakurei` namespace: two
instances on different nodes, each on its own `longhorn-scratch` volume.

CloudNativePG generates the password. The game server reads the whole connection
string from the `uri` key of the `hakurei-app` Secret.

There are no backups yet, because the shared `cnpg-backups` store lives in
`shikanime-postgres`. Deleting the `Cluster` deletes every saved battle and
character.
