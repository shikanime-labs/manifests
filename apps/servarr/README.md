# servarr

The -arr media management stack: one app per medium, all built the same way
(base, components and overlays). Each member is a single-replica StatefulSet
with a Longhorn `config` volume, settings as environment variables from a SOPS
Secret, HTTPS, sign-in with Authelia at the gateway, and its own Envoy Gateway
on the tailnet. All but lidarr keep their data in Postgres. NetworkPolicies wire
the members to prowlarr (indexers), qbittorrent (downloads), bazarr (subtitles)
and jellyfin/seerr (playback/requests).

## Members

- `lidarr/` — music (svc :8686). Queries prowlarr; media and downloads on
  `music-data`.
- `radarr/` — movies (svc :7878). Queries prowlarr; reachable from bazarr, seerr
  and jellyfin; media and downloads on `movies-data`.
- `sonarr/` — TV shows (svc :8989). Queries prowlarr; reachable from bazarr,
  seerr and jellyfin; media and downloads on `shows-data`.
- `whisparr/` — adult content (svc :6969). Queries prowlarr; media on
  `sukebe-videos-data` and `sukebe-scenes-data`, downloads on
  `downloads-whisparr-data`.
