# bazarr

Bazarr (lscr.io/linuxserver/bazarr 1.6.0) manages subtitles for the media stack:
it downloads subs for the movies and shows libraries and is reachable from
prowlarr for indexer lookups. Web UI on :6767 (svc `bazarr`) behind a tailscale
Ingress; database in `bazarr-postgres`, config on PVC `bazarr-config` (512Mi).

## Layout

- `base/` — StatefulSet (http :6767, TCP probes, PUID/PGID/TZ), Service, PVC
  `bazarr-config`, NetworkPolicy (ingress from prowlarr only), VPA; an rclone
  init container seeds `config.yaml` from the `bazarr` Secret.
- `overlays/nishir/` — PVC pinned to `longhorn-standard`, mounts
  `Movies/` of `movies-data` and `Shows/` of `shows-data`, Secret `bazarr`
  (`config.enc.yaml`).
- `overlays/nishir-tailnet/` — tailscale Ingress (host `bazarr`), netpol opened
  to `tailscale-system`, `nishir-media` labels.

## Whisper

Films and episodes without a subtitle that scores high enough can get one from
Whisper. Bazarr only speaks the API of whisper-asr-webservice, so the
`bazarr-whisper` container next to it (`components/whisper/`, a short Python
script on `127.0.0.1:9000`) passes the audio to the `whisper-cpp` app:

- It calls whisper.cpp directly. The inference gateway stops at 50 MiB, a
  two-hour film is about 230 MB, and its fallbacks would send film audio to
  outside providers.
- It sends about five minutes at a time, so Hermes's voice messages wait for one
  piece at most, not for a whole film.
- It refuses translations, because large-v3-turbo can't translate. The language
  profile asks for English only, so videos in other languages get nothing.
- It drops what whisper.cpp hears in the last second of a piece, often invented
  words, and starts the next piece there.

`whisperai.response` is 60 seconds instead of 5, because Bazarr applies it to
sending the whole soundtrack, not only to connecting.

Whisper's subtitles score about 67% for episodes and 75% for films. With
`minimum_score` at 90 and `minimum_score_movie` at 70, films get them on their
own and episodes only through a manual search.
