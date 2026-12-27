# Qbittorrent

qbittorrent-nox (5.3.1-1) is the torrent downloader for the media stack: the
-arr apps hand it downloads, stored per-app under `/downloads` (with
`incomplete/` subfolders) on the `downloads-data` PVCs. Web UI on :8080 (svc
`qbittorrent`), BitTorrent on :6881 tcp+udp, both served via the `qbittorrent`
Envoy Gateway (no separate tracker Service).

## Layout

- `base/` — StatefulSet (http :8080, bittorrent :6881 tcp/udp), Service
  `qbittorrent` (http + bittorrent ports), volumeClaimTemplate `config`,
  NetworkPolicy (ingress from lidarr, maintainerr, prowlarr, radarr, sonarr,
  whisparr and qbittorrent-cleanup), VPA.
- `components/config-sync/` — rclone initContainer copies `qBittorrent.conf`
  from the `qbittorrent` Secret into the `config` volume and mounts the
  `qbittorrent-rclone` ConfigMap.
- `components/oidc/` — OIDC SecurityPolicy and client Secret name reference,
  plus a health HTTPRoute outside the OIDC target.
- `components/tls/` — web UI over HTTPS :8080 (tls.crt/key from Secret
  `qbittorrent-tls`).
- `overlays/nishir/` — Certificate, PVC patch, mounts `downloads-data` plus
  per-arr subPath PVCs (whisparr + incomplete/). Radarr's, Sonarr's and Lidarr's
  are `Downloads/` of `movies-data`, `shows-data` and `music-data`, one mount
  each so a finished download is renamed instead of copied.
- `overlays/nishir-tailnet/` — Envoy Gateway ingress: HTTPRoute for the web
  UI, TCPRoute for the `bittorrent` listener (6881), UDPRoute for the tracker
  (6881).
