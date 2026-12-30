---
name: multi-agent-research
description: Runs a blind multi-agent research pipeline through T3 Code, where child agents on different providers (Claude, Codex, Antigravity) research the same briefs, a blind judge reconciles them, and ranked tables, an HTML page and a cost/time post-mortem come out. Use for multi-agent research on a topic, adding ranked tables to a finished run, smoke-testing the providers, or a post-mortem of a run.
argument-hint: "[full|survey|add-ranking|smoke] <run-title> [topic]"
---

# Multi-agent research

Request: $ARGUMENTS (mode defaults to `full`)

You are the orchestrator, and this only works inside T3 Code: every agent is a child started with `delegate_task`. The tools compose each prompt, keep the timeline and measure; you make the T3 calls, write briefs, move files between workspaces and record incidents.

## Paths

- `$T` = `${CLAUDE_SKILL_DIR}/tools`, `$P` = `${CLAUDE_SKILL_DIR}/prompts`
- `$ROOT` = `${CLAUDE_SKILL_DIR}/runs/<title>`: everything about one run; nothing is written outside it
- `$WORK` = `$ROOT/workspaces` (one dir per letter or role, deleted at close), `$ORCH` = `$ROOT/.orchestrator`, `$STATE` = `$ORCH/state`
- Config: `${CLAUDE_SKILL_DIR}/config.json`. If missing, copy `config.json.example`. `seed.sh` snapshots it to `$ORCH/config.json`, and from then on the run reads only the snapshot (`MAR_CONFIG=<file>` overrides both).

These names are notation: shell state does not persist between Bash calls, so prefix each command with the title, `RUN=<title> python3 $T/…`. A title is a lowercase slug of `[a-z0-9.-]`, at most 40 characters, starting with a letter or digit. `ROOT=<dir>` instead of `RUN` addresses a run stored elsewhere.

## One prompt, start to finish

Every prompt to every agent goes through these steps; the workflows only say which prompt and which files.

1. Compose: `task.py research LETTER BRIEF` for a research brief, `task.py send AGENT WHO PHASE PROMPT_FILE [EXPECT]` for anything else. WHO is a letter, a role or an adapter; EXPECT is the output file, relative to the agent's workspace. It prints `task`, `title`, `target`, `thread` and `timeout_s`.
2. Dispatch, async: `delegate_task` with that `task` verbatim, the `title`, and `target` (its `options` go in `target.options`). If `thread` is set the agent already exists: `t3_thread_send` the `task` to that thread instead, which keeps its context.
3. Record: `task.py started AGENT <threadId> <taskId>` with the ids the T3 call returned. A send into an existing thread returns a new `taskId`, and that is the one a cancel needs.
4. Wait: start one `task.py watch` in the background per batch of prompts, then end your turn. A child's completion wakes you; so does the watch, when nothing is pending (exit 0) or a prompt passed its timeout (exit 3, with the overdue list).
5. Settle each prompt that ended: `task.py settle AGENT PHASE completed|failed|cancelled|timeout`, with the status from the wake notice. For an overdue one, `task_cancel` the `task_id` the watch printed, then settle it as `timeout`. Do what `next` says.

`settle` decides the outcome from the output file, not from what the child said: a completed turn that left no new output is `failed`. Its `next` is one nudge into the same thread, then one fresh agent, then giving up. A timeout is never retried.

## Tools

| Command | Notes |
|---|---|
| `bash $T/seed.sh [PRIOR_DIR]` | Blind mapping, workspaces, run-start event. Copies `PRIOR_DIR/*.md` in as `prior/`. Refuses a started title unless `RESUME=1`. |
| `bash $T/preflight.sh` | Config, briefs, blindness, adapters, pricing, T3 logs, disk. FAIL blocks, WARN does not. |
| `python3 $T/task.py …` | The steps above, plus `nudge AGENT PHASE` and `status`. `--fresh` on `research`/`send` forgets the agent's thread, so the prompt goes to a new child. `--timeout S` overrides the phase's value from `timeouts_s`. |
| `bash $T/smoke.sh init` / `check [ADAPTER...]` | Reset the throwaway run `runs/_smoke`; print one row per adapter (output, resume, usage). |
| `python3 $T/scrub.py SRC DST LABEL` / `--check PATH...` | Drops lines naming a model or tool outside URLs and logs them to `$ORCH/notes.md`; `--check` exits 1 on a hit. |
| `bash $T/timeline.sh AGENT MODEL PHASE EVENT [NOTE]` | The only way to add an event by hand. MODEL is an adapter name or `-`. |
| `python3 $T/metrics.py [--probe AGENT]` | Rebuilds `metrics.jsonl` from the timeline and T3 Code's provider logs. Unmeasured is null, never estimated. |
| `python3 $T/report.py [OUT.html]` | Post-mortem page, default `$ROOT/run-report.html`. Incidents are in section 4. |

Agent names: `res-<letter>-<task>` for a researcher (one child per brief, all in the letter's workspace), the role name for everything else. Phases: `research-T<n>`, `merge`, `judge-pass1`, `rebuttal`, `judge-pass2`, `ranking`, `verify`, `html`.

## Constraints

- **Isolation.** A T3 child starts in the project folder, not in its workspace, so the composed task tells it where to work and every prompt forbids leaving. An agent's workspace under `$WORK` holds only the files its step lists, copied in by you. That is what makes the opinions independent.
- **Blind.** Letters meet adapters only in `$ORCH/mapping.json`. Keep adapter and model names out of `$WORK`, `$ROOT/research/` and every prompt, and do not mention the mapping before the hand-off. You know the mapping, so do not read, compare or summarise reports, disputes or rebuttals, and do not judge them yourself.
- **Scrubbing drops whole lines.** If the topic is itself about these vendors, narrow `identity_terms` in the config before seeding or the findings go with it.
- **Pass `task` verbatim.** Its `[mar:<run>:<agent>]` tag is how `metrics.py` finds the agent's usage, and the timeline comes only from `task.py` and `timeline.sh`.
- **No extra retries** beyond what `settle` offers: each one bills the task's tokens again.
- **Ranker and verifier use different adapters**, and the builder is a new agent that sees no letters.
- **One title, one run.** A new attempt gets a new title (`<title>-2`) unless the user asked to resume.
- **No questions to the user mid-run.** Note the assumption and continue with what exists. A child that asks a question or waits for approval gets the same answer through `t3_thread_send`.
- **Incidents** go to `$ORCH/notes.md` as they happen: UTC time, agent, phase, symptom, cause (verified, or "unknown"), action, which timeline events are superseded, and any follow-up for the skill.

## Running it

- **full** (default): `workflows/full.md`
- **survey** (no judge or rebuttal, cheaper, unadjudicated): `workflows/survey.md`
- **add-ranking** (tables or a second edition for a finished run): `workflows/add-ranking.md`
- **smoke**: `smoke.sh init`, then with `ROOT=${CLAUDE_SKILL_DIR}/runs/_smoke` send each adapter `$P/smoke.md` as agent `smoke-<adapter>`, phase `smoke`, EXPECT `smoke.txt`; when it settles send `$P/smoke-resume.md` as phase `smoke-resume` with the same EXPECT; then `smoke.sh check`. Name the adapters the run uses, roles included.
- **Post-mortem**: `metrics.py`, then `report.py`, then summarise the incidents with their causes from `notes.md`. Prices come from today's `reference/pricing.json`, so an old run can be mispriced; check the notes there.

Before the gate, call `orchestrator_capabilities` and check that every adapter's `provider`, `model` and `options` in the config exist there. An adapter that T3 cannot run, or that fails smoke, is fixed or dropped before any research prompt; unless the user said to wait, drop it, note it and say so in the hand-off. `letters` and `researchers` must stay the same length, or `seed.sh` refuses to seed.
- Before seeding: remove the adapter from `researchers` and one letter from `letters` in a copy of the config, and seed with `MAR_CONFIG=<copy>`.
- After seeding: edit `$ORCH/config.json`, removing the adapter and the letter that `mapping.json` gives it.
- If it also holds a role, give that role another adapter.

When usage comes back null or a provider behaves oddly read `reference/providers.md`; before changing a tool read `reference/gotchas.md`; file formats are in `reference/schemas.md`.

## Hand-off

Lead with the survey label if it was a survey. Then: run title, directory, artifact link if published, path to `report.html`; the judge's summary from `$ORCH/summary.txt` verbatim; minutes and USD per agent and phase with the total, saying that subscription-billed cost is notional; each failed or timed-out event with its cause and what was done; smoke and preflight results; the letter-to-adapter mapping, revealed only now; path to `run-report.html`.
