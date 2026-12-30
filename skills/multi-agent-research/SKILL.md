---
name: multi-agent-research
description: Runs a blind multi-agent research pipeline inside Herdr, where several CLI agents (Claude Code, Codex, Antigravity, prime-agent/pi) research the same briefs, a blind judge reconciles them, and ranked tables, an HTML page and a cost/time post-mortem come out. Use for multi-agent research on a topic, adding ranked tables to a finished run, smoke-testing the research CLIs, or a post-mortem of a run.
argument-hint: "[full|survey|add-ranking|smoke] <run-title> [topic]"
---

# Multi-agent research

Request: $ARGUMENTS (mode defaults to `full`)

The tools own every launch, wait, retry and measurement. You write briefs, move files between workspaces, fill prompts and record incidents.

## Paths

- `$T` = `${CLAUDE_SKILL_DIR}/tools`, `$P` = `${CLAUDE_SKILL_DIR}/prompts`
- `$ROOT` = `${CLAUDE_SKILL_DIR}/runs/<title>`: everything about one run; nothing is written outside it
- `$WORK` = `$ROOT/workspaces` (one dir per agent, deleted at close), `$ORCH` = `$ROOT/.orchestrator`, `$STATE` = `$ORCH/state`
- Config: `${CLAUDE_SKILL_DIR}/config.json`. If missing, copy `config.json.example` and ask the user to fill it in. `seed.sh` snapshots it to `$ORCH/config.json`, and from then on the run reads only the snapshot (`MAR_CONFIG=<file>` overrides both).

These names are notation, not shell variables you can rely on: shell state does not persist between Bash calls, so prefix each command with the title, `RUN=<title> bash $T/…`. A title is a lowercase slug of `[a-z0-9.-]`, at most 40 characters, starting with a letter or digit. `ROOT=<dir>` instead of `RUN` addresses a run stored elsewhere, such as the 2026-09-12 cold-wearable run, which predates `runs/` and sits read-only at the root of the project it was made in.

## Tools

| Command | Notes |
|---|---|
| `bash $T/smoke.sh [ADAPTER...]` | Proves start, prompt, output, session log, usage, resume, model and status per adapter, in the throwaway `runs/_smoke`. Name the adapters the run uses, roles included; the default is every adapter in config. |
| `bash $T/seed.sh [PRIOR_DIR]` | Blind mapping, workspaces, run-start event. Copies `PRIOR_DIR/*.md` in as `prior/`. Refuses a started title unless `RESUME=1`. |
| `bash $T/preflight.sh` | Herdr, briefs, blindness, binaries, API balance, search-key credit, pricing, disk. FAIL blocks, WARN does not. |
| `bash $T/research.sh TASK_FILE...` | Runs the briefs on every letter in parallel and prints an outcome table. Requeues a failure up to 3 attempts; never retries a timeout or a provider error. Exit 1 means a worker died or gave up on starting its agent; stderr names the briefs left in the queue. |
| `bash $T/session.sh start NAME WHO` / `stop NAME` / `status NAME` | WHO is a letter, role or adapter. Researchers are named `res-<l>-<n>`, other agents by role. |
| `bash $T/run.sh NAME PHASE PROMPT_FILE [TIMEOUT_S] [EXPECT_PATH]` | One prompt, settled. Exit 0 done, 1 failed, 2 timeout. Phases: `research-T<n>`, `merge`, `judge-pass1`, `rebuttal`, `judge-pass2`, `ranking`, `verify`, `html`. |
| `python3 $T/scrub.py SRC DST LABEL` / `--check PATH...` | Drops lines naming a model or tool outside URLs and logs them to `$ORCH/notes.md`; `--check` exits 1 on a hit. |
| `bash $T/timeline.sh AGENT MODEL PHASE EVENT [NOTE]` | The only way to add an event by hand. MODEL is an adapter name or `-`. |
| `python3 $T/metrics.py [--probe AGENT]` | Rebuilds `metrics.jsonl` from the timeline and each CLI's own logs. Unmeasured is null, never estimated. |
| `python3 $T/report.py [OUT.html]` | Post-mortem page, default `$ROOT/run-report.html`. Incidents are in section 4. |

`run.sh` can take its timeout plus 30 minutes (grace, then a nudge) and `research.sh` can take hours. Run both in the background with the longest timeout Bash allows. The research workers are detached: if the wait is cut off they carry on, so watch for `$STATE/worker-done-res-<l>-<n>` (a worker that died never writes it; its pid is in `worker-pid-res-<l>-<n>`). Calling `research.sh` while they run would clear the queues and start a second set of workers.

## Constraints

- **Isolation.** An agent sees only its own directory under `$WORK`, with only the files its step lists, copied in by you. That is what makes the opinions independent.
- **Blind.** Letters meet adapters only in `$ORCH/mapping.json`. Keep adapter and model names out of `$WORK`, `$ROOT/research/` and every prompt, and do not mention the mapping before the hand-off. You know the mapping, so do not read, compare or summarise reports, disputes or rebuttals, and do not judge with the Agent tool.
- **Scrubbing drops whole lines.** If the topic is itself about these vendors, narrow `identity_terms` in the config before seeding or the findings go with it.
- **Timing.** Do not call `herdr agent prompt`/`start` directly or hand-write timeline lines; the metrics are built from them.
- **No extra retries** on top of `run.sh` and `research.sh`: each one bills the task's tokens again.
- **Ranker and verifier use different adapters**, and the builder is a fresh session that sees no letters.
- **Never edit `tools/` during a run**; bash reads scripts incrementally and the running copy breaks. Fix afterwards and rerun smoke.
- **One title, one run.** A new attempt gets a new title (`<title>-2`) unless the user asked to resume.
- **`model-drift=<model>` in an outcome** means the TUI switched models. Stop and restart that session before its next prompt.
- **No questions to the user mid-run.** Note the assumption and continue with what exists.
- **Incidents** go to `$ORCH/notes.md` as they happen: UTC time, agent, phase, symptom, cause (verified, or "unknown"), action, which timeline events are superseded, and any follow-up for the skill.

## Running it

- **full** (default): `workflows/full.md`
- **survey** (no judge or rebuttal, cheaper, unadjudicated): `workflows/survey.md`
- **add-ranking** (tables or a second edition for a finished run): `workflows/add-ranking.md`
- **smoke**: run the tool, report the table, fix the adapter's args in `config.json` or the facts in `reference/cli-adapters.md`, rerun.
- **Post-mortem**: `metrics.py`, then `report.py`, then summarise the incidents with their causes from `notes.md`. Prices come from today's `reference/pricing.json`, so an old run can be mispriced; check the notes there.

An adapter that fails the gate is fixed or dropped before any research prompt; unless the user said to wait, drop it, note it and say so in the hand-off. `letters` and `researchers` must stay the same length, or `seed.sh` refuses to seed.
- Before seeding: remove the adapter from `researchers` and one letter from `letters` in a copy of the config, and seed with `MAR_CONFIG=<copy>`.
- After seeding: edit `$ORCH/config.json`, removing the adapter and the letter that `mapping.json` gives it.
- If it also holds a role, give that role another adapter.

When a tool reports odd adapter behaviour read `reference/cli-adapters.md`; before changing a tool read `reference/gotchas.md`; file formats are in `reference/schemas.md`.

## Hand-off

Lead with the survey label if it was a survey. Then: run title, directory, artifact link if published, path to `report.html`; the judge's summary from `$ORCH/summary.txt` verbatim; minutes and USD per agent and phase with the total, separating real money (api-billed, after console reconciliation) from notional subscription cost; each failed or timed-out event with its cause and what was done; smoke and preflight results; the letter-to-adapter mapping, revealed only now; path to `run-report.html`.
