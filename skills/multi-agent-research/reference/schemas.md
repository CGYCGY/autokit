# File schemas

**`$ORCH/timeline.jsonl`**, written only by `tl()` in `tools/lib.sh`: `{"agent","model","phase","event","at","note"?}`. `model` holds the adapter name, so the file is orchestrator-only. Events: `start|end|failed` for phase `session`; `prompt-sent|done|failed|timeout` for work phases; `start|done` for agent `run`, phase `all`. The last terminal event per prompt wins.

**`metrics.jsonl`**, written by `tools/metrics.py` to `$ORCH/` and copied to `$ROOT/`: one line per (agent, phase) and a final `total` line. Fields: `agent, letter, model, tool, phase, started_at, ended_at, wall_seconds, input_tokens, cache_write_tokens, cache_read_tokens, output_tokens, cost_usd, billing (subscription|api), cost_source (session-log|unavailable|n/a), notes`; `total` adds `elapsed_seconds`. Null means not measured.

**`$ORCH/mapping.json`**: `{"A":"<adapter>", ...}`.

**`config.json`**, snapshotted to `$ORCH/config.json`: `letters`, `researchers`, `search_budget{default, enumeration}`, `adapters{provider, model, options, billing}`, `roles{adapter}`, `timeouts_s`, `pricing`, `identity_terms`, `t3_userdata`. An adapter's `model` is both what T3 runs and the pricing key.

**`$WORK`**: `<L>/{tasks,tasks-split,out,prior}` per letter, shared by that letter's researchers; `.task-<phase>.md` files are the prompts `task.py` wrote; `merger/`, `judge/`, `ranker/`, `verifier/`, `builder/` per role.

**`$ROOT`**: `prompts/tasks/T<n>-<slug>.md`, `prompts/tasks-split/`, `prior/*.md`, `research/<L>/T*.md`, `research/<L>.md`, `research/<L>-rebuttal.md`, `research/reconciliation.md`, `research/disputes.md`, `research/ranking*.md`, `REPORT.md`, `report.html`, `metrics.jsonl`, `run-report.html`, `.orchestrator/{timeline.jsonl,metrics.jsonl,mapping.json,config.json,notes.md,summary.txt,logs/,state/}`. Runs are tracked in git, config snapshot included, except `workspaces/`, `logs/` and `state/`. Titles starting with `_` are reserved for the tools; `_smoke` is ignored entirely.

**`$STATE`**: `task-<agent>--<phase>.json` (expect path, its signature when the prompt went out, deadline, attempt, outcome), `thread-<agent>` and `taskid-<agent>` (the T3 ids), `adapter-<agent>`.
