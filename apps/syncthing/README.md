# syncthing

Syncthing file sync (syncthing/syncthing) as a single StatefulSet: web UI
:8384, sync :22000 TCP+UDP, discovery :21027/UDP, all routed through Gateway API
HTTPRoute/TCPRoute/UDPRoute in base. The nishir overlay mounts the shared
Longhorn PVCs (Archives, Downloads, Movies, Music, Sukebe/_, Hermes/_, ...) and
fronts the web UI with a cert-manager certificate served over HTTPS, with a
BackendTLSPolicy for gateway-to-backend TLS.

## Layout

- `base/` — StatefulSet (4Gi `config` volume), Service, HTTPRoutes, TCPRoute,
  UDPRoute, VPA.
- `components/tls/` — serving certificate and HTTPS probes.
- `overlays/nishir/` — Certificate, Gateway, BackendTLSPolicy, tls component,
  data volumes.
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, tailnet hostname,
  NetworkPolicy for Envoy.

## Folder directions

Each Syncthing folder has a type. It lives only in Syncthing's own settings, on
the `config` volume, not in Git. Choose it by who changes the files:

| Who changes the files | Type |
| --- | --- |
| people or apps on the server, and other devices | `sendreceive` |
| only apps on the server, such as a media manager | `sendonly` |
| only other devices, such as a phone that uploads | `receiveonly` |

Copyparty can write to most shared volumes, so check which pods mount the
volume, not only which device filled it.

### Change a type

With `receiveonly`, edits and deletions made on the server stay on the server.
With `sendreceive`, they reach every device that shares the folder. So ask the
maintainer before a change, and look first:

1. Save `/rest/config/folders` to a private file, to have the old types. Don't
   print the API key.

2. Ask for a scan with `POST /rest/db/scan?folder=<id>`, and let nobody edit the
   files until step 5. Without it, a recent deletion isn't counted yet. When the
   scan is done, read `/rest/db/status?folder=<id>`. Go on only if the state is
   `idle`, and `errors`, `needFiles` and `needDeletes` are 0.

3. Read the `receiveOnlyChanged*` values there. They count what the server
   changed and holds back. If one isn't 0 and the folder is shared, stop: the
   switch would send those edits and deletions out. List them with
   `/rest/db/localchanged?folder=<id>`, and ask. In a folder that no device
   shares, only deletions need a question.

4. Change one folder at a time, and only its type:
   `PATCH /rest/config/folders/<id>` with `{"type": "<type>"}`. Wait until it is
   `idle` before the next one.

5. Check that the type is the one you chose, that the number of local files is
   the same and that `errors` is 0.

- Never press "Revert Local Changes" to clear the list: it deletes the files
  that exist only on the server.
- A change of type starts a scan, and Syncthing reads every file again that the
  server had changed. On a large folder on a USB disk that can take hours.
- A scan of a `receiveonly` folder can set modified times back to those of the
  other device. Don't count on a time changed by hand there.
- Setting the old type back doesn't undo what a device already received.
- Before the files of a folder move, check that the folder is in sync, then pause
  it. Resume it once the files and the `.stfolder` marker are in place, or the
  missing files may be sent out as deletions. If the path in the container
  changes too, set the new `path` in the folder's settings while it is paused.
