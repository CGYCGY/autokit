# Why the tools are built this way

Failures, mostly from the September 2026 runs, and the guard each one got. Read before changing a tool, so a guard is not removed as clutter.

## Prompting and settling (`task.py`)
- A model delegated to sub-workers and ended its turn with a "Standing by" stub → no-delegation clause in `prompts/researcher.md` and `rebuttal.md`.
- An apostrophe in a shell-argument prompt broke a launch → the prompt goes to the agent as a file in its workspace.
- Retrying from scratch billed every failed attempt again (×3 on five tasks) → one nudge into the same thread first, then one fresh agent, then stop.
- A status of "done" was wrong often enough (flicker, an agent idle while still fetching) that the outcome is decided by the output file: `settle` calls a completed turn with no new output `failed`.
- A file left by an earlier attempt was taken for finished work → `task.py` records the output file's size and time when the prompt goes out and wants them changed.
- Driving terminal UIs through panes needed guards for trust dialogs, swallowed keystrokes, model-picker overlays and missing `setsid` on macOS → agents are T3 Code children now, and none of that code exists any more. Do not bring a CLI back through a pane.

## Timeouts
- A merge was still writing a 112 KB file at 15 min → merge timeout 45 min plus 20 min grace.
- 1800 s is far too short for an enumeration (≥15 SKUs × 6 groups took Claude Code 55–80 min; DeepSeek was killed three times) → `research_enumeration` 5400 s, selected by the brief's search budget.
- A timeout with a partial file was logged `done` → logged `timeout-partial`, exit 2, file kept.
- The user's policy on timeout is to split the brief and never cut candidates → `Split on timeout:` briefs, run once per letter.

## Search
- One model fired about 2,750 search queries in an hour (60% from sub-agents, loops of up to 21, 16% of results truncated unread) → per-task search budget, one query at a time, no loops, no sub-agents.
- With search unavailable, a model hand-scraped for 30 min until killed; the second attempt took 5 min from cached pages → the resume nudge says to use pages already fetched.

## Measurement
- Hand-written timeline lines had wrong keys → `task.py` and `timeline.sh` are the only writers.
- Totals went stale after add-on phases → `metrics.py` recomputes everything each time.
- Usage was once matched to agents by working directory and start time, and concurrent sessions in one directory got each other's tokens → every prompt carries the agent's tag and usage is found by it.
- The orchestrator can settle a prompt minutes after the agent stopped → the `done` event takes the output file's time, and usage is attributed by which prompt came before it, not by the event window.
- Claude cache writes have separate 5m and 1h rates; Codex cached input is a subset of input; Antigravity is subscription-billed, so its USD is notional.

## Operating
- Judge and rebuttal are 37% of spend and are what made the result trustworthy → full mode stays the default.
