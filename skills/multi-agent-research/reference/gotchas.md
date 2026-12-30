# Why the tools are built this way

Failures, mostly from the September 2026 runs, and the guard each one got. Read before changing a tool, so a guard is not removed as clutter.

## Prompting and settling (`run.sh`, `session.sh`)
- A print-mode model delegated to sub-workers and exited with a "Standing by" stub → no-delegation clause in `prompts/researcher.md` and `rebuttal.md`.
- Stdout redirected into the model's own output file truncated it to 0 on exit, losing about 50 KB of work four times → stdout goes to a side file.
- An apostrophe in a shell-argument prompt broke a launch → prompts are passed by file.
- Retrying from scratch billed every failed attempt again (×3 on five tasks) → resume or nudge once first.
- DeepSeek ran out of balance mid-phase and retries kept hitting the 402 → balance probe in preflight; provider errors stop the resume.
- Matching a bare `401`/`402` anywhere in the session file mistook IDs and prices for provider errors and blocked resume and requeue → only stderr and the last turn's `errorMessage` count.
- `agent_prompt_stalled` read as failure → 2 min of polling.
- Idle/done flicker, and Antigravity idle for minutes while fetching pages, caused false failures and duplicate prompts → done without an output file is re-checked for 3 min, and a changing pane counts as working. `research.sh` counts only plain `attempt N` notes as attempts, because resend and nudge lines had used up the requeue allowance.
- Codex's usage-limit model picker took the next prompt's Enter and the thread silently continued on a cheaper model → Esc on overlays before each prompt, `model-drift=` note after each turn.
- The overlay regex once matched "esc to cancel", Antigravity's permanent footer, and sent Esc mid-turn → the regex must not match `cancel`.
- Claude Code's trust dialog defaults to "No, exit", so a blind Enter quits the CLI; and every new workspace triggers a trust dialog in every CLI → `trust.py` before launch, Down before Enter as fallback.
- A 15 s poll made a 2 s print-mode prompt look stuck, and resuming from a plain shell blocked for its whole timeout → 2 s polls; smoke resumes through `run.sh` with `MAR_RESUME_SESS`.

## Timeouts
- A merge was still writing a 112 KB file at 15 min → merge timeout 45 min plus 20 min grace.
- 1800 s is far too short for an enumeration (≥15 SKUs × 6 groups took Claude Code 55–80 min; DeepSeek was killed three times) → `research_enumeration` 5400 s, selected by the brief's search budget.
- Print-mode `rc=124` with a partial file was logged `done` → logged `timeout-partial`, exit 2, file kept.
- The user's policy on timeout is to split the brief and never cut candidates → `Split on timeout:` briefs, queued once per letter.

## Search
- prime-agent fired about 2,750 Exa queries in an hour (60% from sub-agents, loops of up to 21, 16% of results truncated unread) and emptied the credit in 25 min → per-task search budget, one query at a time, no loops.
- With search keys dead, the model hand-scraped for 30 min until killed; the second attempt took 5 min from cached pages → preflight probes the keys, and the resume nudge says to use pages already fetched.

## Measurement
- Hand-written timeline lines had wrong keys → `tl()` is the only writer.
- Totals went stale after add-on phases → `metrics.py` recomputes everything each time.
- DeepSeek cost was under-reported about 3× because depth-2 sub-agent sessions were not rolled up and the per-message `cost` is a stale table → every file under `session-artifacts/<root>/` is summed; still reconcile with the provider console.
- Antigravity does expose usage, as protobuf inside SQLite → `a_agy` in `metrics.py`.
- Two concurrent print sessions in one workspace pinned the same log → match the prompt text as well as the cwd.
- A symlinked project path never matched the physical cwd the CLIs log → `lib.sh` canonicalises every path.
- Claude cache writes have separate 5m and 1h rates; Codex `cached_input_tokens` is a subset of `input_tokens`; Antigravity is subscription-billed, so its USD is notional.

## Operating
- macOS has no `setsid`, so no research worker started and the wait never ended → workers detach through Python's `os.setsid`, and the wait checks that each worker's pid is alive.
- `pkill -f <pattern>` matched the orchestrator's own shell → kill by pane (`herdr pane close`).
- Editing a tool during a run broke the running copy → never edit `tools/` mid-run.
- Judge and rebuttal are 37% of spend and are what made the result trustworthy → full mode stays the default.
