# Make Hermes and Gufo faster

How to find what slows Hermes down, test a fix, and prove that it helped.
Written after the work of 2027-01-01, whose numbers serve as the baseline.

Work in this order: measure, find one cause, test the fix on real work, open a
pull request, roll it out after a person says yes, measure again. Everything up
to the pull request only reads from the cluster. The tests on Gufo also slow
down real work while they run.

## Measure

### Where the tokens go

Hermes counts tokens per session and per task in SQLite. Kanban runs have their
own database. Open both read-only:

```sh
kubectl -n shikanime-automata exec -i hermes-agent-0 -- python3 - <<'PY'
import sqlite3, time
DB = "file:/var/lib/hermes/%s?mode=ro"
since = time.time() - 48 * 3600
for p in ("", "profiles/reviewer/", "profiles/orchestrator/"):
    db = sqlite3.connect(DB % (p + "state.db"), uri=True)
    print(p, db.execute("""select coalesce(nullif(task, ''), 'main'),
        sum(api_call_count), sum(output_tokens), sum(reasoning_tokens)
        from session_model_usage where last_seen > ?
        group by 1 order by 3 desc""", (since,)).fetchall())
db = sqlite3.connect(DB % "kanban.db", uri=True)
print(*db.execute("""select profile, outcome, count(*),
    round(avg(ended_at - started_at) / 60) from task_runs
    where started_at > ? group by 1, 2""", (since,)), sep="\n")
PY
```

- The task `compression` is the summary that Hermes writes when a conversation
  gets long.
- Output tokens matter most: Gufo reads about 2,400 tokens a second and writes
  40 to 90.
- A run can end as `completed` without a review, because the pull request was
  already closed. Read `task_runs.summary`.
- The other boards are in `kanban/boards/*/kanban.db`. Never search
  `kanban/` recursively: it holds whole checkouts, and the command hangs.

### Where a slow run spends its time

Find the session of the run in the profile's `state.db`: it has no
`parent_session_id`, starts just after `task_runs.started_at`, and its messages
name the card. Order its `messages` by `timestamp`. The time before an
`assistant` message is the model or a summary. The time before a `tool` message
is that tool, named in `tool_name`. Sessions whose `parent_session_id` is that
session are its helper agents.

### How fast Gufo is

Gufo logs one line per request, which ends with the pod:

```sh
kubectl -n shikanime-automata logs gufo-0 | grep event=completed
```

Read `decode_tps` (writing speed), `queue_ms`, `generated_tokens`, `finish` and
`resident_at_admission` (how many requests ran at once). Compare speeds only
between requests with the same `resident_at_admission`. `finish=length` means
that the answer was cut off at `--max-tokens`.

### How long requests wait

VictoriaMetrics keeps the history across restarts:

```sh
kubectl -n monitoring-system port-forward \
  svc/vmselect-vmks-victoria-metrics-k8s-stack 8481 &
q() {
  curl -s localhost:8481/select/0/prometheus/api/v1/query \
    --data-urlencode "query=$1" | jq -c '.data.result[] | [.metric.pod, .value[1]]'
}
# Minutes of the last two days in which a request waited.
q 'sum_over_time((sum({__name__="llamacpp:requests_deferred"}) > bool 0)[2d:1m])'
# The same, while the other Gufo had one of its 4 sessions free.
q 'sum_over_time((
  (max({__name__="llamacpp:requests_deferred",pod=~"gufo-.*"}) > bool 0)
  * (min({__name__="llamacpp:requests_processing",pod=~"gufo-.*"}) < bool 4)
)[2d:1m])'
```

## Test a fix before the pull request

Compare the setting of today with the new one on the same real input. Take at
least three conversations, and read the answers: a fast summary that forgets the
task is worse than a slow one.

To test summaries:

1. Take ended sessions with 40 to 120 messages from a profile's `state.db`.
2. Build the prompt with Hermes's own code, `ContextCompressor` in
   `agent/compaction/context_compressor.py`: `_serialize_for_summary`, then
   `_compute_summary_budget` and `_build_summary_prompt`. These are internal and
   may change. Run the Python of `/nix/store/*-hermes-agent-env` in the pod,
   with `HERMES_HOME` set to an empty temporary folder.
3. Port-forward to one Gufo pod and post the prompt to `/v1/chat/completions`,
   once per setting. Note the time, `finish_reason` and
   `completion_tokens_details.reasoning_tokens`.
4. Check that the summary keeps the task, the limits, the commits and the next
   step.

The conversations are private. Keep them out of Git, pull requests and issues.

Then send one small request through the gateway, as `shikanime/pro-auto`, to see
that a new field reaches Gufo.

## Roll out

| Change | How it goes live |
| --- | --- |
| Gufo, the gateway, the main Hermes agent | Merge here. Flux applies it within ten minutes. Gufo or Hermes restarts |
| Profiles and skills on the cluster | Merge in `shikanime-labs/skills`, then install by hand in the pod |
| Profiles and skills on the other machines | The `skills` input in the `flake.lock` of `shikanime-labs/machines` |

- A restart of Hermes stops the cards that are running, and they start again from
  zero. Merge several changes together.
- In the pod, back up the `config.yaml` of the profile in
  `/var/lib/hermes/backups/`, and add only the new keys. Never use
  `hermes profile update --force-config`: it drops local settings.
- A card that is already running keeps the old settings. Judge only runs that
  started after the change.

To check the live settings, call Hermes's own summary code in the pod, with
`HERMES_HOME=/var/lib/hermes`: `call_llm("compression", messages=...)` in
`agent/auxiliary_client.py`. Then measure again after an hour of normal work, and
once more after a day.

## What we learned

| Finding | Result |
| --- | --- |
| Summaries wrote half of all output, and thought until they were cut off | `reasoning_budget_tokens: 2048` under `auxiliary.compression.extra_body`. Three test summaries took 189 to 263 seconds instead of 319 to 488, and all were complete. Before, two of three were not |
| Most reviews started after the pull request was closed | The webhook also takes `closed`, and the waiting card is finished |
| Gufo 0.46.0 | Writes 10 to 18% faster than 0.45.0: 91 tokens a second alone, 45 with four at once |
| Large reviews waited for helper agents on the same Gufo | Of 64 runs with helpers in 48 hours, 15 gave a review and 26 reached a limit. Proposed in <https://github.com/shikanime-labs/skills/pull/1109> |
| A conversation stays on one Gufo, even when the other is free | In 48 hours, requests waited in about 1,000 minutes. In 80% of those, the other Gufo had a free session. Measure again without helper agents before changing the routing: a move makes the other Gufo read the whole conversation again |

What didn't work:

- **`reasoning_effort: low` for summaries.** Gufo thought as long as before, or
  longer, and one of three summaries was still cut off. `medium` is the same as
  `high` for this model. Only a token limit holds.
- **Removing a request field in the gateway's Lua filters.** They run before the
  gateway rebuilds the request from the original body, on each retry and change
  of model, so the field comes back. Use `bodyMutation` on the
  `AIServiceBackend`. Mistral refuses fields that it doesn't know.

False alarms:

- `kanban dispatcher stuck` in Hermes's log: both review places are taken and
  more cards wait. Hermes works.
- `PodErrorLogBurst` on the inference gateway: a provider without credit refuses
  each request before the next one takes it. This costs about a second per
  request.

## Limits set by the maintainer

- The order of models stays pro, flash, mesh, free.
- Hermes stays on its node.
- Never patch Hermes. Change its settings, its plugins or the skills.
