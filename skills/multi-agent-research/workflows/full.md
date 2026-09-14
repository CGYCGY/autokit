# Full workflow (default): research → merge → judge → rebuttal → judge → rank → verify → build → metrics → hand-off

`export RUN=<title>` first; every tool then resolves `$ROOT=${CLAUDE_SKILL_DIR}/runs/<title>` and `$WORK=runs/<title>/workspaces`. `T=${CLAUDE_SKILL_DIR}/tools`. Paths below are relative to that run; nothing is written elsewhere. Every agent action goes through a tool; never hand-write timeline lines or call `herdr agent prompt` directly.

## 0. Gate
1. `bash $T/smoke.sh` for every adapter the run will use. Any FAIL row → fix `config.json` / `reference/cli-adapters.md` and rerun. Do not start research on a failing adapter.
2. `bash $T/seed.sh [PRIOR_DIR]` → refuses a started title (new title or `RESUME=1`); mapping (never read it aloud), `$ROOT/prior/` copied from PRIOR_DIR, workspaces, `run start` event.
3. `bash $T/preflight.sh` → must print PREFLIGHT PASS. A WARN on search means slower research; a FAIL on balance means top up first.

## 1. Research (per task dependency layer)
Task briefs live in `$ROOT/prompts/tasks/`. Group them by dependency (a brief that needs another brief's output runs in a later call):
- `bash $T/research.sh T1-*.md T2-*.md …` for the independent layer (blocks until all letters drain).
- Merge step between layers when a layer needs a union of the letters' outputs (e.g. a brand list): copy each letter's file to `$ROOT/research/<L>/` via `scrub.py`, put the scrubbed copies as `<L>.md` into `$WORK/merger/` with the brief, `session.sh start merger merger`, `run.sh merger merge <prompt from prompts/merger.md with {N},{FILES},{BRIEF},{OUT}>  "" $WORK/merger/<OUT>`, copy `<OUT>` to `$ROOT/research/` and into every `$WORK/<L>/`, `session.sh stop merger`.
- Next layers: `bash $T/research.sh T7-*.md`, then `bash $T/research.sh T8-*.md`.
- Outcome table printed per call; a letter with a `failed` after 3 attempts or a `timeout` continues with what exists (a timed-out brief with a `Split on timeout:` line has its split briefs queued automatically; they show in the same table). Record the gap in `$ORCH/notes.md`.
- Keep one interactive session per letter open (`res-<l>-1`) for the rebuttal; `session.sh stop` the others.

## 2. Collect and scrub
For each letter: `python3 $T/scrub.py $WORK/<L>/out/<file> $ROOT/research/<L>/<file> <L>-<task>` per file; concatenate in task order into `$ROOT/research/<L>.md` with `# T<n>` headings (missing task → `# T<n>\n（未完成 / not delivered）`; a split brief that a letter never needed → `（未分配 / not assigned）`). Split briefs that ran go into the judge's `tasks/` next to the originals. `python3 $T/scrub.py --check $ROOT/research/*.md` must print 0 hits.

## 3. Judge pass 1
`mkdir $WORK/judge`; copy `tasks/` and the `<L>.md` files only. `session.sh start judge judge`. Fill `prompts/judge-pass1.md` ({N}, {FILES}) into `$STATE/judge1.md`; `run.sh judge judge-pass1 $STATE/judge1.md "" $WORK/judge/disputes.md`. Copy `disputes.md` to `$ROOT/research/` (check non-empty only). Leave the judge session open.

## 4. Rebuttal (one round)
If `disputes.md` says no disputes, skip. Copy `disputes.md` into every `$WORK/<L>/`. Fill `prompts/rebuttal.md` ({L}, {LETTERS}) per letter; run all letters concurrently in background: `run.sh res-<l>-1 rebuttal <file> "" $WORK/<L>/REBUTTAL.md &`; `wait`. Missing reply → write `（未回应）/ NO REPLY`. Scrub copies to `$ROOT/research/<L>-rebuttal.md`. `session.sh stop` every researcher.

## 5. Judge pass 2
Copy rebuttals into `$WORK/judge/`. Fill `prompts/judge-pass2.md` ({REBUTTALS}, {SECTIONS}, {LANG}); `run.sh judge judge-pass2 <file> "" $WORK/judge/REPORT.md`. Copy `REPORT.md` → `$ROOT/`, `reconciliation.md`, `disputes.md` → `$ROOT/research/`; save the printed summary (`herdr agent read judge --lines 40`) to `$ORCH/summary.txt`. `session.sh stop judge`.

## 6. Rank and verify (different adapters, see config roles)
`$WORK/ranker/` gets `REPORT.md` (+ merged list). `session.sh start ranker ranker`; `run.sh ranker ranking <prompts/ranker.md filled: {EDITION}=strict, {ADMISSION_RULE}=every row keeps a source link copied verbatim from REPORT.md; a row with no link cannot be ranked and is listed under the table> "" $WORK/ranker/ranking.md`. Then `$WORK/verifier/` gets `REPORT.md` + `ranking.md`; `session.sh start verifier verifier`; `run.sh verifier verify prompts/verifier.md "" $WORK/verifier/ranking-verified.md`. Optional relaxed edition: same pair with {EDITION}=relaxed, {ADMISSION_RULE}=an inline evidence grade suffices, unlinked rows tagged. Copy results to `$ROOT/research/`; `scrub.py --check` them; stop both sessions.

## 7. Build
`$WORK/builder/` gets `REPORT.md`, `reconciliation.md`, the verified ranking file(s). `session.sh start builder builder`; `run.sh builder html <prompts/builder.md filled: {LANGS}, {EDITION_SWITCH}, {RANKING_INPUTS}, {PUBLISH}> "" $WORK/builder/report.html`. Check size > 50 KB and `data-lang` present; copy to `$ROOT/report.html`; read the artifact link from the pane if publishing. `session.sh stop builder`.

## 8. Close
`bash $T/timeline.sh run - all done`; `python3 $T/metrics.py`; `python3 $T/report.py`; reconcile any api-billed adapter against its provider console and note the delta in `$ORCH/notes.md`; `rm -rf "$WORK"`. Hand-off per `templates/handoff.md`.
