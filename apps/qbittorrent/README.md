# qbittorrent

qbittorrent-nox is the torrent downloader for the media stack: the -arr apps
hand it downloads, stored per-app under `/downloads` (with `incomplete/`
subfolders) on `downloads-data` or the app's own media volume. Web UI on :8080
(svc `qbittorrent`), BitTorrent on :6881 tcp+udp, both served via the
`qbittorrent` Envoy Gateway (no separate tracker Service).

## Layout

- `base/` — StatefulSet (http :8080, bittorrent :6881 tcp/udp, 512Mi `config`
  volume), Service, HTTPRoutes, TCPRoute and UDPRoute for :6881, NetworkPolicy
  (the -arr apps, maintainerr, qbittorrent-cleanup), VPA.
- `components/config-sync/` — an rclone init container that copies the settings
  from the `qbittorrent` Secret to the config volume at start.
- `components/oidc/` — sign-in with Authelia at the gateway (SecurityPolicy) and
  its callback route.
- `components/tls/` — web UI over HTTPS :8080 (tls.crt/key from Secret
  `qbittorrent-tls`).
- `overlays/nishir/` — Certificate, Gateway, BackendTLSPolicy, all components,
  `downloads-data`. Radarr's, Sonarr's, Lidarr's and Whisparr's folders are
  `Downloads/` of `movies-data`, `shows-data`, `music-data` and
  `sukebe-videos-data`, one mount each so a finished download is renamed instead
  of copied.
- `overlays/nishir-tailnet/` — GatewayClass, EnvoyProxy, tailnet hostname.
