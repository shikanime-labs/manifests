# garage

S3 storage for the Nix cache (dxflrs/garage): one pod that creates its own
layout, key and `nix-cache` bucket at first start. S3 answers on
`garage.i.shikanime.studio`, path-style only, in region `garage`.

There is one copy of the data and no backup: everything in it can be built
again. An app whose data can't be lost needs a cluster of three nodes first,
which means starting over with an empty Garage.

The admin API and its web interface (port 3903) are not published. Use
`kubectl -n shikanime-forge exec garage-0 -- /garage status`.

## Layout

- `base/` — StatefulSet, Service, HTTPRoutes, NetworkPolicy, VPA and
  `garage/garage.toml`.
- `components/monitoring/` — metrics scrape and alert.
- `overlays/nishir/` — hostname, bucket name, and the `garage-env` Secret: the
  RPC secret and the key of the bucket.
- `overlays/nishir-tailnet/` — labels.
