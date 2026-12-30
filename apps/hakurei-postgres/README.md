# hakurei-postgres

CloudNativePG cluster for [hakurei](../hakurei), in the `hakurei` namespace of
the virtual cluster [hakurei-vcluster](../hakurei-vcluster), which also runs
the operator: two instances on different nodes. While the second one keeps up,
a commit waits until it has it too, so losing one machine loses nothing. While
it is down or catching up, commits don't wait, and losing the first one then
loses the latest ones.

CloudNativePG generates the password. The game server reads the whole connection
string from the `uri` key of the `hakurei-app` Secret.

Flux never deletes the `Cluster` or the virtual cluster, even when their manifests
are removed. Deleting either by hand removes the volume claims, but Longhorn keeps
the volumes.

## Backups

The instances use `longhorn-standard`, so Longhorn takes a snapshot of each volume
every hour and sends one to its backup bucket every day, kept for a week. If both
instances are lost for good, up to a day of play is lost.

The other databases archive to the `cnpg-backups` bucket instead, which allows
restoring to any moment. That needs the bucket's keys inside the virtual cluster.

## Restore a backup

The backup is a copy of a whole Postgres volume. A temporary pod starts Postgres
on it, and the data is copied into the running database, which replaces what is
there. Everything after the backup is lost.

`kubectl` is nishir's here, and `inner` is the virtual cluster's:

```sh
inner() {
  kubectl --kubeconfig hakurei.kubeconfig --server https://localhost:8443 "$@"
}
```

[hakurei-vcluster](../hakurei-vcluster#access) says how to get that file and open
the port.

1. Stop the game, and keep Flux from starting it again. The ResourceSet writes the
   game's Kustomization, so it is paused too:

   ```sh
   kubectl -n flux-system annotate resourceset hakurei \
     fluxcd.controlplane.io/reconcile=disabled --overwrite
   flux -n hakurei suspend kustomization apps-hakurei
   inner -n hakurei scale deploy/hakurei --replicas=0
   ```

2. If the database itself is broken, replace it with an empty one. Skip this if
   it still runs. Longhorn keeps the old volumes:

   ```sh
   inner -n hakurei delete cluster hakurei
   flux -n hakurei reconcile kustomization apps-postgres-hakurei
   inner -n hakurei wait cluster/hakurei --for=condition=Ready --timeout=5m
   ```

3. In Longhorn's Backup page, restore the newest good backup of
   `hakurei-1-x-hakurei-x-hakurei` or `hakurei-2-x-hakurei-x-hakurei`. Either one
   will do. On the restored volume, create a PV and PVC named `hakurei-restore`
   in the namespace `hakurei`.

4. Start Postgres on it with `kubectl apply -f`:

   ```yaml
   apiVersion: v1
   kind: Pod
   metadata:
     name: hakurei-restore
     namespace: hakurei
   spec:
     automountServiceAccountToken: false
     containers:
       - name: postgres
         image: <imageName from base/cluster.yaml>
         command:
           - sh
           - -euc
           - |
             D=/restore/pgdata
             chmod 0700 $D
             rm -f $D/postmaster.pid $D/standby.signal
             echo 'local all all trust' >/tmp/hba
             printf "%s\n" "hba_file='/tmp/hba'" "listen_addresses=''" \
               "unix_socket_directories='/tmp'" >/tmp/conf
             exec postgres -D $D -c config_file=/tmp/conf
         env:
           - name: PGHOST
             value: /tmp
         securityContext:
           allowPrivilegeEscalation: false
           capabilities:
             drop:
               - ALL
         volumeMounts:
           - name: restore
             mountPath: /restore
     securityContext:
       fsGroup: 26
       runAsNonRoot: true
       runAsUser: 26
       seccompProfile:
         type: RuntimeDefault
     volumes:
       - name: restore
         persistentVolumeClaim:
           claimName: hakurei-restore
   ```

5. Take the data out, then put it into an empty database on the primary. Don't go
   on to the second block if the first one failed:

   ```sh
   kubectl -n hakurei exec hakurei-restore -- pg_dump -Fc hakurei >hakurei.dump
   ```

   ```sh
   primary=$(inner -n hakurei get cluster hakurei \
     -o jsonpath='{.status.currentPrimary}')
   on_primary() {
     kubectl -n hakurei exec -i "$primary-x-hakurei-x-hakurei" -c postgres -- "$@"
   }
   on_primary dropdb --if-exists --force hakurei &&
     on_primary createdb --owner=hakurei hakurei &&
     on_primary pg_restore --no-owner --role=hakurei --exit-on-error \
       -d hakurei <hakurei.dump &&
     echo restored
   ```

   If it doesn't end with `restored`, keep the game stopped, fix the cause and run
   the second block again.

6. Once it is restored, start the game again, then remove what the restore needed:

   ```sh
   inner -n hakurei scale deploy/hakurei --replicas=2
   flux -n hakurei resume kustomization apps-hakurei
   kubectl -n flux-system annotate resourceset hakurei \
     fluxcd.controlplane.io/reconcile=enabled --overwrite
   kubectl -n hakurei delete pod/hakurei-restore pvc/hakurei-restore
   ```

   Delete the restored volume in Longhorn, and `hakurei.dump`, which holds
   players' data.

This was rehearsed on 2026-12-28 on a test cluster with Postgres 18, and a
copy of a running standby's volume in place of step 3. The battle in it went
on from where the copy was taken. The Flux and Longhorn steps have not been
tried. Emptying the database first was added later, and tried on a single
Postgres.
