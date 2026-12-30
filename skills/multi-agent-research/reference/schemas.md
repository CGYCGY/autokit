# File schemas

**`$ORCH/timeline.jsonl`**, written only by `tl()` in `tools/lib.sh`: `{"agent","model","phase","event","at","note"?}`. `model` holds the adapter name, so the file is orchestrator-only. Events: `start|end|failed` for phase `session`; `prompt-sent|done|failed|timeout` for work phases; `start|done` for agent `run`, phase `all`. The last terminal event per prompt wins.

**`metrics.jsonl`**, written by `tools/metrics.py` to `$ORCH/` and copied to `$ROOT/`: one line per (agent, phase), one `startup` line per session, a final `total` line. Fields: `agent, letter, model, tool, phase, started_at, ended_at, wall_seconds, input_tokens, cache_write_tokens, cache_read_tokens, output_tokens, cost_usd, billing (subscription|api), cost_source (session-log|unavailable|n/a), notes`; `total` adds `elapsed_seconds`. Null means not measured.

**`$ORCH/mapping.json`**: `{"A":"<adapter>", ...}`.

**`config.json`**, snapshotted to `$ORCH/config.json`: `letters`, `researchers`, `search_budget{default, enumeration}`, `adapters{kind, model, billing, args, bin?, resume_flag?, session_dir?, artifacts_dir?}`, `roles{adapter, sessions?}`, `timeouts_s`, `search_providers`, `pricing`, `identity_terms`. An adapter's `model` is the pricing key (and Codex's drift check); the model that runs is set by `args`, or for agy by its own settings file.

**`$WORK`**: `<L>/{tasks,tasks-split,out,prior}` per researcher; `merger/`, `judge/`, `ranker/`, `verifier/`, `builder/` per role.

**`$ROOT`**: `prompts/tasks/T<n>-<slug>.md`, `prompts/tasks-split/`, `prior/*.md`, `research/<L>/T*.md`, `research/<L>.md`, `research/<L>-rebuttal.md`, `research/reconciliation.md`, `research/disputes.md`, `research/ranking*.md`, `REPORT.md`, `report.html`, `metrics.jsonl`, `run-report.html`, `.orchestrator/{timeline.jsonl,metrics.jsonl,mapping.json,config.json,notes.md,summary.txt,logs/,state/}`. Runs are tracked in git, config snapshot included, except `workspaces/`, `logs/` and `state/`. Titles starting with `_` are reserved for the tools; `_smoke` is ignored entirely.
