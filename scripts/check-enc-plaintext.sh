#!/bin/sh
# Reject plaintext secret values inside *.enc.yaml files: a secret-shaped key
# carrying a credential-charset value (8+ chars) that is not sops-encrypted
# (ENC[...]) or a digest ($...) fails the check.
# ponytail: key-name + value-shape regex, not entropy analysis; widen if a false negative appears.
set -eu

fail=0
for f in $(find . -name '*.enc.yaml' -not -path './.git/*'); do
  hits=$(grep -nE '^[[:space:]]*[A-Za-z_]*([Ss]ecret|[Pp]assword|[Tt]oken|[Aa]pi_?[Kk]ey|[Kk]ey|[Pp]assphrase)[A-Za-z_]*:[[:space:]]+[A-Za-z0-9+/=_@.-]{8,}$' "$f" \
    | grep -vE ':[[:space:]]*(ENC\[|\$\{|\$pbkdf2|\$argon2|\$2[aby])' \
    | grep -vEi '(_path|_file|_id|_dir|_url|_name|_rotation):' || true)
  if [ -n "$hits" ]; then
    echo "FAIL $f"
    echo "$hits"
    fail=1
  fi
done

# Self-test: a plaintext fixture must fail; ENC and non-secret values must pass.
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
printf 'client_secret: hunter2hunt\n' > "$t/bad.enc.yaml"
printf 'client_secret: ENC[AES256_GCM,data:x,iv:y,tag:z,type:str]\n' > "$t/good.enc.yaml"
printf 'signing_key_path: /data/matrix.signing.key\n' > "$t/path.enc.yaml"
check() { grep -nE '^[[:space:]]*[A-Za-z_]*([Ss]ecret|[Pp]assword|[Tt]oken|[Aa]pi_?[Kk]ey|[Kk]ey|[Pp]assphrase)[A-Za-z_]*:[[:space:]]+[A-Za-z0-9+/=_@.-]{8,}$' "$1" \
  | grep -vE ':[[:space:]]*(ENC\[|\$\{|\$pbkdf2|\$argon2|\$2[aby])' \
  | grep -vEi '(_path|_file|_id|_dir|_url|_name|_rotation):' || true; }
if [ -n "$(check "$t/bad.enc.yaml")" ]; then
  echo "fixture: plaintext correctly flagged"
else
  echo "fixture: FAILED to flag plaintext"; fail=1
fi
if [ -z "$(check "$t/good.enc.yaml")" ] && [ -z "$(check "$t/path.enc.yaml")" ]; then
  echo "fixture: ENC and path values correctly allowed"
else
  echo "fixture: FAILED to allow ENC/path"; fail=1
fi

exit "$fail"
