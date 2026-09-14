---
name: multi-agent-research
description: Runs a blind multi-agent research pipeline inside Herdr — several CLI researchers (Claude Code, Codex, Antigravity, prime-agent/pi) answer the same task briefs in isolated workspaces, a blind judge reconciles them with one rebuttal round, a ranker and a separate verifier build ranked tables, a builder makes the HTML page, and metrics plus a post-mortem are produced from live timing and each CLI's own logs. Use when user asks to "run a multi-agent research", "research X with several agents", "blind judge the reports", "rank and verify the report", "smoke test the research agents", or "post-mortem the research run".
argument-hint: "[full|survey|add-ranking|smoke] <run-title> [topic]"
---

# Multi-agent research

## Purpose
Orchestrate isolated CLI researchers, a blind judge, a rebuttal round, ranker + verifier, and an HTML builder, with every launch, wait, retry, scrub and measurement done by the bundled tools so last run's failures cannot recur.

## Variables
USER_INPUT: $ARGUMENTS
SKILL_DIR: ${CLAUDE_SKILL_DIR}
T: `${CLAUDE_SKILL_DIR}/tools`
CONFIG: `${CLAUDE_SKILL_DIR}/config.json` (copy from `config.json.example` if missing; adapters, roles, timeouts, search budget only — no paths); `seed.sh` snapshots it to `$ROOT/.orchestrator/config.json`
RUN: the run title from USER_INPUT, slugged (lowercase, `[a-z0-9.-]`, spaces to `-`, ≤ 40 chars, no leading `-`/`_`/`.`); `export RUN=<title>` once before any tool. Every run is self-contained in `${CLAUDE_SKILL_DIR}/runs/<title>/` (= ROOT: `prompts/tasks/`, `prior/`, `research/`, `.orchestrator/`, `REPORT.md`, `report.html`, `metrics.jsonl`, `run-report.html`); WORK = `runs/<title>/workspaces/`. Nothing is written outside `runs/<title>/`.
LEGACY: the 2026-09-12 cold-wearable run predates `runs/` and stays at the project root (`SKILL_DIR/../../..`); it is read-only reference. To post-mortem or add-ranking it, `export ROOT=<project root>` instead of RUN.
MODE: `full` (default) | `survey` | `add-ranking` | `smoke`

## Instructions
- **Isolation**: an agent runs only in its own dir under `$WORK` and never reads anything above it; it gets only the files its workflow step lists, copied in by you. `$WORK` is removed at the end.
- **Blind**: letters map to adapters only in `$ROOT/.orchestrator/mapping.json` (written by `seed.sh`). Never write an adapter or model name into `$WORK`, `$ROOT/research/`, or any prompt; never read, compare or summarise reports, disputes or rebuttals yourself; never use the Agent tool for judging. `scrub.py --check` before anything leaves `$WORK`.
- **Timing**: only the tools write `timeline.jsonl`. Never call `herdr agent prompt`/`start` directly and never hand-write an event; if you must record something, use `timeline.sh`.
- **Gate first**: `smoke` then `preflight` before the first research prompt, every run. A failing adapter is fixed or dropped before spending a phase on it.
- **Retry policy is in `run.sh`**: it nudges or resumes once, then returns; `research.sh` requeues a failed task up to 3 attempts and never retries a timeout or a provider error. Do not add retries on top. A timeout keeps the partial file; if the brief carries `Split on timeout: a.md b.md` (reserve briefs in `$ROOT/prompts/tasks-split/`), `research.sh` queues those for that letter instead of cutting scope. Enumeration briefs use `timeouts_s.research_enumeration`.
- **Ranker and verifier must be different adapters**; the builder is a fresh session that sees no letters.
- **Mode `survey` skips judge and rebuttal** and must be labelled as unadjudicated in the page and the hand-off.
- **Incidents** go to `$ROOT/.orchestrator/notes.md` using `templates/notes-entry.md` at the moment they happen, not reconstructed.
- **Never edit `tools/` while a run is in progress** (bash reads scripts incrementally); fix afterwards and rerun `smoke`.
- **One title, one run**: `seed` refuses a title whose `.orchestrator/` already has a mapping or timeline unless `RESUME=1`; a new attempt gets a new title (e.g. `<title>-2`). Prior material is a path passed to `seed`, copied into the run, never linked.
- **Model drift**: a `model-drift=<model>` note on a run.sh outcome means the TUI switched models (an overlay took a keystroke); `session.sh stop` and `start` that agent before its next prompt and record it in notes.md.
- **Do not ask the user questions mid-run**; state assumptions in notes.md and continue with what exists.

## Tools
### smoke
- **Run:** `bash ${CLAUDE_SKILL_DIR}/tools/smoke.sh [ADAPTER...]`
- **Args:** `adapter (str, optional, repeatable) — default: every adapter in config`
- **Does:** Starts every adapter in parallel in a throwaway run and checks start, prompt, output file, session log, usage extraction, resume and model unchanged; one row per adapter, exit 1 on any FAIL.
- **Triggers:** "smoke test the agents", "check the CLIs still work"
### preflight
- **Run:** `bash ${CLAUDE_SKILL_DIR}/tools/preflight.sh`
- **Args:** none
- **Does:** Checks Herdr, config, isolation, briefs, blind prompts, binaries, API balance probes, search key credit, pricing coverage, disk; PREFLIGHT PASS or exit 1.
- **Triggers:** "preflight", "are we ready to run"
### seed
- **Run:** `bash ${CLAUDE_SKILL_DIR}/tools/seed.sh [PRIOR_DIR]`
- **Args:** `prior_dir (path, optional) — earlier material copied into each researcher's prior/`
- **Does:** Refuses an already-started title unless `RESUME=1`; writes the random blind mapping if missing, copies prior material into `$ROOT/prior/`, creates `$WORK/<L>/{tasks,out,prior}` from `$ROOT/prompts/tasks/`, logs run start.
- **Triggers:** "seed the workspaces", "set up the run"
### session
- **Run:** `bash ${CLAUDE_SKILL_DIR}/tools/session.sh start|stop|status NAME [WHO]`
- **Args:** `name (str, required) — res-<l>-<n> or a role name`, `who (str, required for start) — letter, role, or adapter`
- **Does:** Splits a pane in the agent's workspace, pre-trusts it in the CLI's config (`tools/trust.py`), starts the adapter, absorbs any remaining dialog, logs session start/end; stop closes the pane.
- **Triggers:** "start the judge", "close the researcher sessions"
### run
- **Run:** `bash ${CLAUDE_SKILL_DIR}/tools/run.sh NAME PHASE PROMPT_FILE [TIMEOUT_S] [EXPECT_PATH]`
- **Args:** `name`, `phase (research-T<n>|merge|judge-pass1|rebuttal|judge-pass2|ranking|verify|html)`, `prompt_file`, `timeout_s (optional, from config)`, `expect_path (optional) — output file that proves completion`
- **Does:** Sends one prompt, settles through stalls, dialogs, flicker and grace, resumes or nudges once, logs the outcome; exit 0 done / 1 failed / 2 timeout.
- **Triggers:** "prompt the merger", "send the judge pass 2"
### research
- **Run:** `bash ${CLAUDE_SKILL_DIR}/tools/research.sh TASK_FILE...`
- **Args:** `task_file (name, required, repeatable) — briefs under $WORK/<L>/tasks/ that can run concurrently`
- **Does:** Queue-feeds the briefs to every letter with up to N sessions each, requeues failures up to 3 attempts, blocks until drained, prints an outcome table.
- **Triggers:** "run the research layer", "launch T1–T6 on all researchers"
### scrub
- **Run:** `python3 ${CLAUDE_SKILL_DIR}/tools/scrub.py SRC DST LABEL` or `--check PATH...`
- **Args:** `src, dst, label` or `--check paths`
- **Does:** Copies with identity-naming lines removed (logged to notes.md); `--check` exits 1 on any model/tool name outside URLs.
- **Triggers:** "scrub the reports", "check nothing names a model"
### timeline
- **Run:** `bash ${CLAUDE_SKILL_DIR}/tools/timeline.sh AGENT MODEL PHASE EVENT [NOTE]`
- **Args:** as listed; MODEL = adapter name or `-`
- **Does:** Appends one correctly keyed event (used for `run - all done` and manual notes).
- **Triggers:** "log run done"
### metrics
- **Run:** `python3 ${CLAUDE_SKILL_DIR}/tools/metrics.py [--probe AGENT]`
- **Args:** `--probe agent (optional) — print sessions/tokens found for one agent`
- **Does:** Builds `metrics.jsonl` from the timeline and each adapter's own logs (Claude projects, Codex sessions, Antigravity SQLite, prime/pi sessions + sub-agent artifacts), priced from `reference/pricing.json`; nulls, never estimates.
- **Triggers:** "compute the metrics", "how much did it cost"
### report
- **Run:** `python3 ${CLAUDE_SKILL_DIR}/tools/report.py [OUT.html]`
- **Args:** `out (path, optional) — default $ROOT/run-report.html`
- **Does:** Self-contained post-mortem HTML: summary, phase cost/time, per-agent table, incidents with notes, inconsistencies, full timeline.
- **Triggers:** "post-mortem", "run report"

## Workflow
### Phase 1: Resolve mode and config
Parse USER_INPUT for MODE and RUN; `export RUN`; ensure CONFIG exists (copy from example and stop for the user to fill only if it is missing entirely). If `runs/<title>/.orchestrator/timeline.jsonl` exists and the user did not ask to resume, choose a fresh title and say so. Confirm task briefs exist in `$ROOT/prompts/tasks/`; if not, write them from `templates/task-brief.md` from the user's topic, one brief per independent sub-question, with dependency notes. For a brief that may not fit its timeout (an enumeration), also write its split halves into `$ROOT/prompts/tasks-split/` and name them in the brief's `Split on timeout:` line.
### Phase 2: Gate
Run `smoke` then `seed` then `preflight`. Stop on FAIL and report the row; never skip the gate to save time.
### Phase 3: Execute the mode
**Read:** `workflows/full.md` (default), `workflows/survey.md`, or `workflows/add-ranking.md`. Follow it step by step using only the tools above. **Read:** `reference/cli-adapters.md` when a tool reports an unexpected adapter behaviour.
### Phase 4: Close
`timeline run - all done`, `metrics`, `report`, console reconciliation for api-billed adapters, `rm -rf "$WORK"`, hand-off per `templates/handoff.md`.

## Cookbook
### Smoke only
- **IF:** USER_INPUT contains "smoke" or "test the agents"
- **THEN:** run `smoke` tool (with the named adapters if any) and report the table; fix `config.json` args or `reference/cli-adapters.md` paths if a column fails, then rerun.
- **EXAMPLES:** "smoke test the research agents", "does antigravity still work with the skill"
### Adapter fails at gate
- **IF:** `smoke` or `preflight` prints FAIL for one adapter and the user has not said to wait
- **THEN:** record it in notes.md, drop that adapter from `researchers` for this run (letters shrink accordingly), continue with the rest; say so in the hand-off.
- **EXAMPLES:** "deepseek is out of balance again", "codex won't start"
### Ranking add-on
- **IF:** USER_INPUT names a finished run title (`runs/<title>/REPORT.md` exists) and asks for ranked tables or a second edition
- **THEN:** `export RUN=<title>`; **Read:** `workflows/add-ranking.md`.
- **EXAMPLES:** "add top-10 tables", "make a relaxed edition with a switch"
### Post-mortem of a finished run
- **IF:** USER_INPUT names a run title whose `.orchestrator/timeline.jsonl` exists (or the legacy root run) and asks for a report of the run, cost, or what went wrong
- **THEN:** `export RUN=<title>` (legacy: `export ROOT=<project root>`); run `metrics` then `report`; summarise incidents from the report's section 4 with causes from notes.md.
- **EXAMPLES:** "report of this run", "why were there failures"

## Supporting Files
- `config.json.example` — adapters, roles, timeouts, pricing path; copy to `config.json`
- `prompts/` — researcher, merger, judge-pass1/2, rebuttal, ranker, verifier, builder, resume-nudge, smoke templates with `{PLACEHOLDERS}`
- `workflows/` — full, survey, add-ranking step lists
- `reference/cli-adapters.md` — per-CLI launch flags, log locations, usage fields, status semantics
- `reference/gotchas.md` — the 2026-09-12 incident list and the fix each one got
- `reference/schemas.md` — timeline, metrics, mapping, config, workspace layout
- `reference/pricing.json` — rate cards with sources and validity notes
- `templates/` — task brief, hand-off, notes entry
- `runs/<title>/` — one self-contained directory per run (tracked); `runs/_smoke/` is the smoke tool's throwaway run; see `runs/README.md`

## Report
Follow `templates/handoff.md`. Always include the smoke and preflight results, the incident list, real vs notional cost, and the mode.
