# hakurei-flagd

[flagd](https://flagd.dev) for [hakurei](../hakurei): the switches that turn the
game's features on and off through [OpenFeature](https://openfeature.dev). It
runs in the `hakurei` namespace, and only the game server reaches it.

## Switch a feature

In `overlays/nishir/flags.json`, set the feature's `defaultVariant` to `off` (or
back to `on`) and merge. Flux then replaces flagd, and running servers follow the
new one within seconds. The game server itself doesn't restart, and nobody is
disconnected. If flagd can't start with the new file, the old one keeps running.
Fix the file soon: if that old pod is evicted, it can't start again.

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

- `base/` — Deployment, Service, NetworkPolicy, VPA.
- `overlays/nishir/` — `flags.json`.
