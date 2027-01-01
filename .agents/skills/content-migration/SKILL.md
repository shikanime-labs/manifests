---
name: content-migration
description: Use when sorting, renaming or moving files in the shared content volumes, such as films, shows, music, photos, documents or an inbox folder.
version: 0.1.0
author: Shikanime Deva, Claude Code
license: Apache-2.0
platforms: [linux, macos]
metadata:
  hermes:
    tags: [content, media, servarr, syncthing, copyparty, nishir]
    related_skills: [storage-authoring, workload-migration]
---

# Sort Files in the Content Volumes

Put each file where its kind belongs, with a name that its app understands, and
without losing anything. A move here reaches other devices through Syncthing,
and the media apps record every path.

This is about files. To move a volume or its claim, load `workload-migration`.

## 1. Find where a file belongs

Each shared volume keeps its files in one folder at its top, mounted with
`subPath`. Put nothing beside it. Copyparty mounts nearly everything, so use its
paths to look around: `/data/<path>` in pod `copyparty-0`, namespace
`shikanime-media`.

| Path in Copyparty | What belongs there | Who moves the files |
| --- | --- | --- |
| `movies` | films | Radarr |
| `shows` | series | Sonarr |
| `music` | albums | Lidarr |
| `sukebe/Videos/Scenes`, `Movies` | videos that Whisparr knows | Whisparr |
| `sukebe/Videos/Import` | videos that Whisparr doesn't know yet | you |
| `sukebe/Shows`, `sukebe/Doujins` | series, comics, picture sets, videos | you |
| `timeline/Photos` | photos and renders | ask first |
| `staging` | inbox: uploads from phones, loose files | you |
| `sync` | documents and projects in use | ask first |
| `archives` | finished papers and records | ask first |
| `obsidian` | notes | Obsidian only |
| `games`, `sukebe/Games` | games | nobody: a game needs its files in place |
| `downloads` | running downloads | nobody: qBittorrent needs the paths |

Check the mounts before you rely on a path:

```bash
grep -A3 -E 'name: .*-data$' apps/*/overlays/nishir/patch-sts.yaml \
  apps/servarr/*/overlays/nishir/patch-sts.yaml
```

Two folders on the same volume: a move is a rename. Two volumes: it is a copy
and a deletion, even when one is mounted inside the other, as `Import` is inside
`Videos`.

## 2. Name it

When an app manages the folder, its own naming settings win. Otherwise copy the
pattern that the neighbours use:

| Folder | Pattern |
| --- | --- |
| `movies` | `<Title> (<Year>)/` |
| `shows` | `<Title> (<Year>) [tvdb-<id>]/Season NN/`, specials in `Specials` |
| `music` | `<Artist>/<Album>/` |
| `sukebe/Videos/Scenes` | `<Studio>/<Title or code>/<file>` |
| `sukebe/Videos/Import` | the same as `Scenes` |
| `sukebe/Shows` | `<Title>/Season NN/<file>` |
| `sukebe/Doujins/Mangas` | `<Creator or series>/<Title>.cbz` |
| `sukebe/Doujins/Photos` | `<Creator>/<Set>/<number>.jpg` |
| `sukebe/Doujins/Videos` | `<Creator>/<Title>/<Title>.mp4` |
| `timeline/Photos/Camera` | `<Year>/`, a shoot in `<Year>/<Event>/` |
| `timeline/Photos/Renders` | `<Year>/<Event>/` |

- Spell a studio, creator or artist exactly as the folder that exists, also in
  upper and lower case. Look for it before you make a new one.
- A studio can have two names, one per language. Use the spelling that `Scenes`
  has, even when a catalogue writes it differently. Look the product code up
  before you pick a studio: [Look up a studio](#look-up-a-studio).
- Keep the file names of photos and picture sets: they hold the date or the
  order.
- Keep a file name that you can't improve with certainty. A wrong name is worse
  than an ugly one.
- Compare names with their non-Latin letters. Without them, Japanese names
  become empty and all match each other.

### Look up a studio

Metatube on nishir searches public catalogues by product code. The token stays
in the pod:

```bash
kubectl -n shikanime-media exec deploy/metatube -- sh -c '
  busybox wget -q -T 25 -O - --header "Authorization: Bearer $TOKEN" \
    "http://127.0.0.1:8080/v1/movies/search?q=<CODE>&provider=JAV321"'
```

1. The search gives the id in the catalogue, without a studio. Always name the
   provider: without one it answers 404.
2. `/v1/movies/FANZA/<id>` gives `maker`, `label`, `runtime` and the date. For a
   Getchu number, ask `/v1/movies/Getchu/<number>` directly: its studio is in
   `label`.
3. Compare the running time with the video, because two studios can use the same
   code. Read it with `ffprobe -v error -show_entries format=duration <file>` in
   the Whisparr pod, and add up the parts of a video in two parts. Up to 3
   minutes of difference is normal.
4. No entry? See which studio Whisparr has for other videos with the same
   letters before the number. That is a hint, not a proof.

Ask for one code at a time, with a pause. Send the code only, never a file name.
"Not found" doesn't mean that the folder is wrong: leave the video where it is.

## 3. Look and plan

1. List the files once, without checksums, and only the folder you sort. Some
   volumes are on slow USB disks:

   ```bash
   kubectl -n shikanime-media exec copyparty-0 -- nice -n 19 \
     find /data/<path> -type f -printf '%s\t%T@\t%U:%G\t%p\0' >before.bin
   ```

2. Put every file in one class: sure, already there, unknown, damaged. "Sure"
   needs two signs that agree, such as the code in the name and the length of
   the video. Everything else stays where it is and goes on the list for the
   maintainer.

3. Keep companion files with their main file: `.nfo`, subtitles, covers, a
   `trailers` folder with its `.strm` links, and `.xmp` beside a photo, which
   holds its corrected date, place and edits.

4. Write the plan as old and new path, one per line. Look for two files with
   the same new path, also when only upper and lower case differ.

5. Show counts per class. Wait for a yes before you move files, unless the task
   already asks for the move.

## 4. Let the app move its own files

In `movies`, `shows`, `music` and `Scenes`, use the manual import of the app. A
file moved by hand loses its link there, counts as missing and may be downloaded
again.

- Ask for matches one leaf folder at a time. A large folder gives no answer in
  time: `GET /api/v3/manualimport?folder=<folder>&filterExistingFiles=false`,
  with `/api/v1/` in Lidarr. Read the API key inside the pod, never print it.
- Accept a match only without a rejection, and when the item has no file yet.
- Import in copy mode, and name the files. Then check that the item has its
  file, and the size and the owner of the copy.
- An item that the app doesn't know: don't add it without asking.

## 5. Move the rest by hand

- Stay on one volume when you can. Use `mv -n`, which never overwrites, and
  check each result: it also says nothing when it skips a file.
- Across volumes: copy with `cp -p`, compare `sha256sum` of both files, and
  only then ask for the deletion of the source.
- Start with one file, check it, then go on in small batches.
- Files belong to `1000:1000`, and modified times stay as they were.
- Log each old and new path in a private file, so that it can be undone.
- Before a large move, look at the free space, at the health of the volume and
  at running backups: `storage-authoring`, Before touching live storage.

Syncthing covers most of these folders. Read Folder directions in
`apps/syncthing/README.md` first. In a folder that other devices share, a move
on the server is a deletion and a new file there. Syncthing also reads moved
files again, within minutes or at its next scan. That keeps a USB disk busy for
a long time, so check that no backup or other long read is due.

## 6. Ask first

- Deleting anything: a source after a copy, a duplicate, an unreadable file, an
  empty folder. Name the files in the question.
- `archives` and `sync`. Don't open or list private papers to find out what
  they are.
- `timeline`: Immich knows its photos by path, and a moved one becomes a new
  photo.
- A folder that the maintainer sorts by hand, such as `Import/0`.

## Pitfalls

- **Markers look like rubbish.** Leave `.stfolder`, `.stignore`, `.stversions`
  and other hidden files at the top of a folder alone.
- **An empty folder can be a missing mount.** Check the mount before you call
  files lost, and before a media app starts.
- **Jellyfin sees a renamed file as a new one.** Its watched mark may be lost.
  Say so before renaming.
- **A folder with only a trailer link is often a duplicate.** The video may be
  under the other name of its studio. Compare the links before you call one
  missing, and ask before removing it.
- **An inbox stays.** Leave an emptied folder such as `Import/0` in place.
- **Titles are private.** This repository is public. Report counts, and keep
  names of files, people and studios out of commits and pull requests.

## Verification

List the folder again. The number of files and the total size are the same as
before, apart from deletions that were approved. Each line of the log exists at
its new path and not at the old one. The app shows no new missing item, and
Syncthing shows no error for the folder.
