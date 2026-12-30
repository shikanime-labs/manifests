"""Queue a pull request webhook as one reviewer card, without a model call.

Runs as the `script` of the `github-pr` route. Printing nothing drops the
event, because the card now holds the work. When the board can't be used, the
payload is printed back so that Hermes handles the event the old way.
"""

import json
import subprocess
import sys

WAITING = {"triage", "todo", "scheduled", "ready"}


def kanban(*args):
    result = subprocess.run(
        ["hermes", "kanban", *args, "--json"],
        capture_output=True,
        check=True,
        text=True,
        timeout=9,
    )
    return json.loads(result.stdout)


def create(title, body, key):
    return kanban(
        "create",
        title,
        "--body",
        body,
        "--assignee",
        "reviewer",
        "--created-by",
        "github-pr",
        "--idempotency-key",
        key,
        "--max-runtime",
        "1h",
        "--priority",
        "-10",
    )


def queue(payload):
    repo = payload["repository"]["full_name"]
    pull = payload["pull_request"]
    head = pull["head"]["sha"]
    name = f"{repo}#{pull['number']}"
    title = f"Review {name}"
    if any(
        card["title"] == title and card["status"] in WAITING
        for card in kanban("list", "--assignee", "reviewer")
    ):
        return
    body = (
        f"Review {pull['html_url']} with `sks-review`, without pushing or "
        "merging.\n\n"
        f"- Requested at head {head}. Review the head that is live when you "
        "start.\n"
        "- When it is merged or closed by then, complete this card and say "
        "so.\n"
        "- Done when one review is posted on the pull request.\n"
    )
    key = f"review:{name}@{head}"
    card = create(title, body, key)
    # The key returns the card that this head already has. Once that one has
    # ended, a new event is a new request.
    if card["status"] not in WAITING | {"running"}:
        create(title, body, f"{key}:{pull['updated_at']}")


def main():
    raw = sys.stdin.read()
    try:
        queue(json.loads(raw))
    except (
        KeyError,
        OSError,
        TypeError,
        ValueError,
        subprocess.SubprocessError,
    ) as error:
        print(f"review card not queued: {error!r}", file=sys.stderr)
        print(raw)


if __name__ == "__main__":
    main()
