# hakurei-flagd

[flagd](https://flagd.dev) for [hakurei](../hakurei): the switches that turn the
game's features on and off through [OpenFeature](https://openfeature.dev). It
runs in the `hakurei` namespace of the virtual cluster
[hakurei-vcluster](../hakurei-vcluster).

## Switch a feature

In `overlays/nishir/flags.json`, set the feature's `defaultVariant` to `off` (or
back to `on`) and merge. Once Flux has applied it, running servers follow within
about two minutes, with no restart and no disconnection.

This needs a game build that includes
[PR 517](https://github.com/shikanime-studio/hakurei/pull/517). Older builds
ignore flagd.

- `"state": "DISABLED"` does **not** switch a feature off: the server then uses
  its own default, which is on. So does a flag that is missing from the file.
- The file is public. Never put a player's sign-in subject in a targeting rule.

What each flag stops is in
[the game's documentation](https://github.com/shikanime-studio/hakurei/blob/main/docs/feature-flags.md).
A new flag starts in the game's `manifests/base/flags.json`: copy it here to be
able to switch it.

## When flagd is down

Servers keep the last switches that they read. A server that starts meanwhile
exits and retries until flagd answers.

## Layout

- `base/` — Deployment, Service.
- `overlays/nishir/` — `flags.json`.
