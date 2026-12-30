import os
import re
import stat
import sys
import tempfile
from pathlib import Path

MANAGED_KEYS = ("GITHUB_TOKEN", "A2A_OWN_TOKEN", "INFERENCE_API_KEY")
MANAGED_NAMES = frozenset(key.encode("ascii") for key in MANAGED_KEYS)
ASSIGNMENT = re.compile(
    rb"""^\s*(?:export[ \t]+)?"""
    rb"""(?P<name>"[A-Za-z_][A-Za-z0-9_]*"|'[A-Za-z_][A-Za-z0-9_]*'|[A-Za-z_][A-Za-z0-9_]*)\s*="""
)
BOM = b"\xef\xbb\xbf"


def source_values():
    values = {}
    for key in MANAGED_KEYS:
        value = os.environ.get(key)
        if not value or "\n" in value or "\r" in value:
            raise ValueError(f"{key} is missing, empty, or multiline")
        try:
            escaped = value.replace("\\", "\\\\").replace("'", "\\'")
            encoded = ("'" + escaped + "'").encode("utf-8")
        except UnicodeError as error:
            raise ValueError(f"{key} cannot be encoded") from error
        values[key] = encoded
    return values


def is_managed(line, first):
    candidate = line[len(BOM):] if first and line.startswith(BOM) else line
    match = ASSIGNMENT.match(candidate)
    return bool(match and match.group("name").strip(b"\"'") in MANAGED_NAMES)


def reconciled(content, values):
    kept = [
        line
        for index, line in enumerate(content.splitlines(keepends=True))
        if not is_managed(line, index == 0)
    ]
    prefix = b"".join(kept)
    if prefix and not prefix.endswith(b"\n"):
        prefix += b"\n"
    suffix = b"".join(
        key.encode("ascii") + b"=" + values[key] + b"\n" for key in MANAGED_KEYS
    )
    return prefix + suffix


def write_if_changed(path, content):
    if path.exists():
        if path.read_bytes() == content and stat.S_IMODE(path.stat().st_mode) == 0o600:
            return
    descriptor, temporary = tempfile.mkstemp(
        dir=path.parent, prefix=".env.", suffix=".tmp"
    )
    try:
        with os.fdopen(descriptor, "wb") as stream:
            stream.write(content)
            stream.flush()
            os.fsync(stream.fileno())
        os.chmod(temporary, 0o600)
        os.replace(temporary, path)
    finally:
        if os.path.exists(temporary):
            os.unlink(temporary)


def main():
    if len(sys.argv) != 2:
        raise ValueError("usage: seed-env.py HERMES_HOME")
    values = source_values()
    root = Path(sys.argv[1])
    root.mkdir(parents=True, exist_ok=True)
    targets = [root / ".env"]
    profiles = root / "profiles"
    if profiles.is_dir():
        targets.extend(
            sorted(path / ".env" for path in profiles.iterdir() if path.is_dir())
        )
    for target in targets:
        original = target.read_bytes() if target.exists() else b""
        write_if_changed(target, reconciled(original, values))


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError) as error:
        print(f"managed-env: {error}", file=sys.stderr)
        sys.exit(1)
