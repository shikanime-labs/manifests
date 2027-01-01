---
name: whisparr-recovery
description: Use when Whisparr and its video folders disagree, when a scene with a video counts as missing, or when videos in Import have to move to their scene.
version: 0.1.0
author: Shikanime Deva, Claude Code
license: Apache-2.0
platforms: [linux, macos]
metadata:
  hermes:
    tags: [whisparr, servarr, media, postgres, nishir]
    related_skills: [database-recovery, storage-authoring]
---

# Whisparr Library Recovery

Compare what Whisparr records with what is on disk, then repair only what
differs. Comparing is read-only. Every repair and every move needs a clear yes
from the maintainer, and deleting a video needs one that names it.

Report counts and item numbers. Keep file titles and the API key out of
messages, commits and pull requests.

## Where things are

- App: pod `whisparr-0` in `shikanime-media`. Its root folder is
  `/data/videos`, with `Scenes` and `Movies` inside.

- `/data/videos/Import` is a second volume mounted inside the first. A move
  from there to `Scenes` is a copy and a deletion, never a rename.

- Database: cluster `whisparr` in `shikanime-postgres`, database `whisparr`.
  Read from a standby. Find the primary for writes:

  ```bash
  kubectl -n shikanime-postgres get cluster.postgresql.cnpg.io whisparr \
    -o jsonpath='{.status.currentPrimary}'
  ```

## 1. Compare

List the files once, without checksums. The disks are slow and shared:

```bash
kubectl -n shikanime-media exec whisparr-0 -- nice -n 19 \
  find /data/videos -type f -printf '%s\t%p\0' >files.bin
```

Open the database read-only:

```bash
kubectl -n shikanime-postgres exec -i <standby-pod> -c postgres -- \
  env PGOPTIONS='-c default_transaction_read_only=on' psql -d whisparr -At
```

An item is a row of `"Movies"`, also when it is a scene. Its file is a row of
`"MovieFiles"`. The link is stored in both directions, and a healthy item has
both:

```sql
select count(*) from "Movies" m
join "MovieFiles" f on f."Id" = m."MovieFileId" and f."MovieId" = m."Id";
```

The full path is `"Movies"."Path"`, a slash, then `"MovieFiles"."RelativePath"`.

| Finding | How to see it |
| --- | --- |
| Only on disk | path in the listing, not in the database |
| Only in Whisparr | path in the database, not in the listing |
| Lost link | `f."MovieId" = m."Id"`, but `m."MovieFileId"` is 0 or another file |
| Recorded twice | the same `"MovieId"` and `"RelativePath"` on two rows |
| Never matched | `"MovieId"` is 0, and the full path is in `"OriginalFilePath"` |

A `.strm` file in a `trailers` folder is a trailer link, not a missing video.
Keep non-Latin letters when comparing names: without them, Japanese names
become empty and all match each other.

## 2. Read the API

The key must not leave the pod. Keep the single quotes:

```bash
kubectl -n shikanime-media exec whisparr-0 -- sh -c '
  K=$(sed -n "s:.*<ApiKey>\(.*\)</ApiKey>.*:\1:p" /config/config.xml)
  [ -n "$WHISPARR__AUTH__APIKEY" ] && K=$WHISPARR__AUTH__APIKEY
  printf "X-Api-Key: %s" "$K" | curl -sk -H @- \
    "https://localhost:${WHISPARR__SERVER__SSLPORT}/api/v3/health"'
```

`movie/<id>`, `rootfolder` and `command` work the same way.

## 3. Repair a lost link or a duplicate record

Back up first, from the primary, and check the copy:

```bash
kubectl -n shikanime-postgres exec <primary-pod> -c postgres -- \
  sh -c 'pg_dump -Fp -d whisparr | gzip -c' >whisparr.sql.gz
gzip -t whisparr.sql.gz
gzip -dc whisparr.sql.gz | grep -c 'PostgreSQL database dump complete'
```

Use the plain format: an older local `pg_restore` can't read a custom-format
archive from a newer server, so that copy can't be checked.

Then repair in one transaction on the primary, with `ON_ERROR_STOP=1` and a
`lock_timeout`. Roll back unless all of this holds:

1. No row of `"Commands"` has `"Status"` 0 or 1, so nothing is queued or
   running.
2. The rows, locked with `for update`, still have the ids, `"MovieId"` and
   `"Size"` that you saw in step 1.
3. Each statement changes exactly one row.

For a lost link:

```sql
update "Movies" set "MovieFileId" = <file>
where "Id" = <item> and "MovieFileId" = 0;
```

For a duplicate, keep the record that the item points to. Delete the other row
of `"MovieFiles"` only if its path and size are the same. In the same
transaction, look in `"MetadataFiles"`, `"ExtraFiles"` and `"SubtitleFiles"`
for its `"MovieFileId"`: there are no foreign keys, so the database accepts a
reference to a missing row.

Don't delete a duplicate record in the interface or through the API. That can
delete the real video. Whisparr shows the new values without a restart.

## 4. Move a video from Import to its scene

1. Check that both volumes are healthy, that the target has room, and that
   nothing else reads the disk heavily.

2. Ask for a match, one leaf folder at a time. The whole of `Import` gives no
   answer in time:
   `GET manualimport?folder=<folder>&filterExistingFiles=false`

3. Accept a match only when Whisparr's answer, the code in the file name and
   the length of the video agree, the answer has no rejection, and the scene
   has no file yet. Leave everything else where it is and report it.

4. Import it in copy mode, with the values of the answer, and name the file so
   that no other folder is covered. `POST command` with:

   ```json
   {
     "name": "ManualImport",
     "importMode": "copy",
     "files": [
       {
         "path": "",
         "folderName": "",
         "movieId": 0,
         "quality": {},
         "languages": [],
         "releaseGroup": "",
         "indexerFlags": 0
       }
     ]
   }
   ```

5. Wait until `GET command/<id>` says `completed`. Check `hasFile`, the path,
   the size, the owner `1000:1000`, and `sha256sum` of both files.

6. Do one video completely before the next ones. Delete a source only after
   the checksums match again and the maintainer has said yes to that deletion.

## Pitfalls

- **An empty mount looks like deleted videos.** After a change to the volumes,
  check that `Scenes` and `Import` both show their files before Whisparr
  starts: its nightly refresh reads the disk again.
- **The nightly refresh doesn't repair this.** It neither restored a lost link
  nor updated the list of unmatched files.
- **A folder made only for a trailer can belong to root.** Whisparr then can't
  save images there. Give that folder to `1000:1000`, like its neighbours.
- **A rename in these folders costs a full read.** Syncthing reads the renamed
  files again at its next scan, and Jellyfin sees new paths.

## Verification

The count of healthy links equals the videos in `Scenes` and `Movies`. The
number of files changed only by what was approved, and the items show
`hasFile: true` in the API.
