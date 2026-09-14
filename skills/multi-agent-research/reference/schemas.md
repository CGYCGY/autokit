# File schemas

## `$ORCH/timeline.jsonl` (written only by `tl()` in `tools/lib.sh`)
`{"agent","model","phase","event","at","note"?}` — `model` holds the adapter name (claude/codex/agy/prime/pi) so the file is orchestrator-only; `event` ∈ start|end (phase `session`), prompt-sent|done|failed|timeout (work phases), start|done (agent `run`, phase `all`). Last terminal event per prompt wins.

## `$ORCH/metrics.jsonl` (written by `tools/metrics.py`, copied to `$ROOT/metrics.jsonl`)
One line per (agent, phase) plus one `startup` line per session and a final `total` line:
`agent, letter, model, tool, phase, started_at, ended_at, wall_seconds, input_tokens, cache_write_tokens, cache_read_tokens, output_tokens, cost_usd, billing (subscription|api), cost_source (session-log|unavailable|n/a), notes`. `total` adds `elapsed_seconds`. Null means not measured, never estimated.

## `$ORCH/mapping.json`
`{"A":"<adapter>", ...}` — the only place letters meet adapters. Never copied into `$WORK`, `$ROOT/research/`, or a prompt.

## `$ORCH/config.json`
Copy of the skill config used for this run (`seed.sh` writes it). Keys: letters, researchers, search_budget{default, enumeration}, adapters{kind, model, billing, args, bin?, resume_flag?, session_dir?, artifacts_dir?}, roles{adapter, sessions?}, timeouts_s, search_api, pricing, identity_terms.

## Workspace layout under `$WORK`
`<L>/{tasks,out,prior}` per researcher; `merger/`, `judge/`, `ranker/`, `verifier/`, `builder/` per role; `smoke-<adapter>/` only during `smoke.sh`. Everything of value is copied to `$ROOT/research/` before `$WORK` is removed.

## Run layout: `${CLAUDE_SKILL_DIR}/runs/`
`<title>/` = `$ROOT` (one per run, tracked); `<title>/workspaces/` = `$WORK` (agent dirs, gitignored, removed at close); `_smoke/` (smoke tool only; `_` prefix reserved). `.orchestrator/logs/` and `.orchestrator/state/` are runtime and gitignored. The 2026-09-12 cold-wearable run predates this layout and stays at the project root (legacy, `ROOT` override).

## `$ROOT` (= `runs/<title>/`) deliverables
`prompts/tasks/T<n>-<slug>.md`, `prior/*.md` (copied input, if any), `research/<L>/T*.md`, `research/<L>.md`, `research/<L>-rebuttal.md`, `research/reconciliation.md`, `research/disputes.md`, `research/ranking*.md`, `REPORT.md`, `report.html`, `metrics.jsonl`, `run-report.html`, `.orchestrator/{timeline.jsonl,metrics.jsonl,mapping.json,config.json,notes.md,summary.txt,logs/,state/}`.
