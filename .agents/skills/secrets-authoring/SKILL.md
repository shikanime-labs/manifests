---
name: secrets-authoring
description: Use when adding, editing, or removing SOPS-encrypted secrets (*.enc.*) in this repo.
version: 0.3.0
author: Shikanime Deva, Hermes Agent
license: Apache-2.0
platforms: [linux, macos]
metadata:
  hermes:
    tags: [sops, age, secrets, encryption, nishir]
    related_skills: [manifests-change, overlay-authoring, flux-ks-recovery]
---

# SOPS Secrets Authoring

AGENTS.md §Secrets owns the contract: field-level encryption via per-app
`encrypted_regex` rules in `flake.nix`, `*.enc.*` naming, Flux
transparent decryption. This skill owns what is repo-specific about
editing those files — where silent data loss and non-encrypting
failures live here.

## Edit Mechanics

The generic decrypt-edit-encrypt flow, re-encryption guards, and
store-format rules are owned by the catalog skill
`sks-edit`, `references/sops-secrets.md` — load it before touching a
`.enc.*` file.
Repo-specific notes on top of it:

- `.enc.env` files are **dotenv**, not YAML (the
  `sops_age__list_N__map_enc` keys are the tell):

  ```bash
  sops --input-type dotenv --output-type dotenv -d <file>.enc.env
  # encrypt likewise; YAML codec on dotenv fails with
  # "cannot unmarshal !!str ... into map[string]interface{}"
  ```

- The repo has no `.sops.yaml` — the dev shell writes the rules of
  `flake.nix` to a file and sets `SOPS_CONFIG` to it. Run `sops` inside
  `nix develop` or direnv, and it finds the right rule by path. When it
  prints `no matching creation rules found`, you are outside the shell, or
  the path matches no rule.

- A file in a format that sops does not know (XML, TOML, PEM) is encrypted
  whole and named `<name>.<ext>.enc.json`. Map it back in
  `secretGenerator`: `<name>.<ext>=<dir>/<name>.<ext>.enc.json`.

- To change one value and leave the layout alone, pipe it to `sops`:

  ```bash
  jq -Rs . < /path/to/value | sops set --value-stdin <file> '["<key>"]'
  ```

  Never write the value on the command line. Other users of the computer, the
  shell history and the transcript can keep it. Remove the last newline of the
  value first if the app does not expect one, and delete the plain file
  afterwards.

- To encrypt text that is not at its final path, sops 3.13+ needs a scratch
  rules file: it rejects bare `--age` flags, and
  `creation_rules.path_regex` matches the INPUT path being encrypted, so a
  `/tmp` plaintext never matches a repo path rule — use a throwaway rule
  `path_regex: ".*"` carrying the file's real `encrypted_regex` and full
  recipient set. Only the ciphertext installs. `age:` list entries must
  be bare recipient strings; `{recipient: ...}` maps fail (`expected string in list`).

- Encrypt capturing STDOUT programmatically. Never `>` redirect into
  the target — a failed sops run truncates it to zero bytes
  (`git checkout -- <file>` restores). Verify the file exists and
  roundtrip-decrypts after every encrypt; zero bytes = failed, not
  succeeded.

- Edit with a real YAML library, never `sed` append (indentation
  mistakes stay masked behind later errors for rounds). Validate before
  encrypting: `yaml.safe_load` parses AND the semantic delta vs the
  decrypted `main` version is exactly the intended subtree.

## Recipients

Extract ALL recipients from the target file's own `sops.age` metadata
and re-encrypt against the FULL set:

```bash
awk '/- recipient:/{print $NF}' <enc-file>
```

Taking only the first silently drops every other key — on nishir that
killed cluster Flux decryption for the whole repo (`no identity matched
any of the recipients`). A single recipient is normal only when the
original had one; always count first. Cluster-decrypting files
typically carry workstation + one key per consuming cluster. Do not
introduce a recipient-set change in an edit PR — round-trip on the file
with its own recipients.

## Pitfalls

- Check the per-app `encrypted_regex` in `flake.nix` BEFORE assuming
  which keys are ciphertext. A new `.enc.*` file needs its regex entry
  first, or nothing you intended encrypts.
- **Deleting a key needs key-level consumer checks**, not just `env:` /
  `envFrom:` sweeps: cert-manager `passwordSecretRef` references,
  config-file-embedded secrets (the key interpolated inside a mounted
  config), and any CR field pointing at the generated Secret's key.
- Never commit decrypted output; never print a whole decrypted file
  (line ranges and grep counts only).
- **`nix fmt` may re-indent `.enc.yaml`.** The file stays readable: the
  formatter changes the layout, never the order of keys. Never sort the keys
  of an encrypted file by hand or with a tool: that breaks the MAC, and
  Flux can't read the file any more. After formatting, check that each
  changed file still decrypts, and throw the output away:
  `sops -d <file> >/dev/null && echo ok`.
- `nix eval` / flake builds read the GIT tree — stage edited files
  before any eval assertion.
- Encrypting rewrites every value (fresh nonce/MAC): a one-block
  semantic change renders as a ~145-line diff. Expected; say so in the
  PR body.
- secretGenerator output hash: changed encrypted VALUES change the
  generated Secret name → pod template hash → automatic sts restart
  after merge. Check pod `startedAt` against merge time before ordering
  a manual rollout.

## Verification

`sops -d <file> | yaml parse` (or dotenv) succeeds with the intended
delta; recipients in the new metadata match the original set;
`kustomize build` of the consuming overlay renders; CI treefmt clean.
