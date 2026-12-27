# Servarr

The -arr media management stack: one app per medium, all built the same way
(base + components/tls + overlays). Each -arr member is a single-replica
StatefulSet with a Longhorn config PVC, a TLS component flipping the listener
to HTTPS, and a tailscale EnvoyProxy LB on `nishir-tailnet`. NetworkPolicies
wire the members to prowlarr (indexers), bazarr (subtitles), maintainerr and
jellyfin/seerr (playback/requests).

## Members

- `lidarr/` — music (svc :8686). Queries prowlarr; media and downloads on
  `music-data`.
- `radarr/` — movies (svc :7878). Queries prowlarr; reachable from bazarr, seerr
  and jellyfin; media and downloads on `movies-data`.
- `sonarr/` — TV shows (svc :8989). Queries prowlarr; reachable from bazarr,
  seerr and jellyfin; media and downloads on `shows-data`.
- `whisparr/` — adult content (svc :6969). Queries prowlarr only; media on
  `sukebe-videos-data` and `sukebe-scenes-data`.
- `radarr-postgres/` — PostgreSQL backing radarr, svc :5432; 2Gi `data`
  volumeClaimTemplate.
- `sonarr-postgres/` — PostgreSQL backing sonarr, svc :5432; 2Gi `data`
  volumeClaimTemplate.
- `whisparr-postgres/` — PostgreSQL backing whisparr, svc :5432; 2Gi `data`
  volumeClaimTemplate.
