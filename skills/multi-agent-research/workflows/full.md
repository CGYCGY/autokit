# Full workflow

Path names are defined in SKILL.md. Prefix every command with `RUN=<title>`. Fill prompt placeholders into a file under `$STATE/` and pass that file to `run.sh`. `run.sh` counts any non-empty EXPECT file as finished work, so that path must not exist before the prompt goes out. Pass `""` as the timeout to get the phase's value from `timeouts_s`.

briefs → smoke → seed → preflight → research (with merges between layers) → scrub → judge pass 1 → rebuttal → judge pass 2 → rank → verify → build → close

**Briefs.** Written from `templates/task-brief.md` into `$ROOT/prompts/tasks/`, one per independent sub-question, with dependencies stated. A brief that may not fit its timeout (an enumeration) also gets split halves in `$ROOT/prompts/tasks-split/`, named on its `Split on timeout:` line: a timeout then queues the halves for that letter instead of cutting scope.

**Gate.** Smoke, seed, preflight, in that order; all three must pass before the first research prompt. A balance FAIL means top up first. A search WARN only means slower research.

**Research.** One `research.sh` call per dependency layer, for example `research.sh T1-*.md T2-*.md` with the real file names. A letter that ends in `failed` or `timeout` continues with what exists, partial file included; note the gap. Afterwards keep `res-<l>-1` open for the rebuttal and stop the other sessions.

**Merge**, when a later layer needs the union of the letters' answers (a brand list, say). Scrub each letter's file into `$ROOT/research/<L>/`, copy the results as `<L>.md` with the brief into `$WORK/merger/`, start `merger`, and run phase `merge` with `$P/merger.md` ({N}, {FILES}, {BRIEF}, {OUT}), expecting `$WORK/merger/<OUT>`. Copy `<OUT>` to `$ROOT/research/` and into every `$WORK/<L>/`, then stop the merger.

**Scrub.** `scrub.py $WORK/<L>/out/<file> $ROOT/research/<L>/<file> <L>-<task>` per file. Concatenate in task order into `$ROOT/research/<L>.md` under `# T<n>` headings. A missing task gets `（未完成 / not delivered）`; a split brief the letter never needed gets `（未分配 / not assigned）`. `scrub.py --check $ROOT/research/*.md` must report 0 hits.

**Judge pass 1.** `$WORK/judge/` gets `tasks/` (plus any split briefs that ran) and the `<L>.md` files, nothing else. Start `judge`; phase `judge-pass1` with `$P/judge-pass1.md` ({N}, {FILES}), expecting `$WORK/judge/disputes.md`. Copy `disputes.md` to `$ROOT/research/`, checking only that it is non-empty. Leave the session open; pass 2 needs its context.

**Rebuttal**, one round, skipped when `disputes.md` says there are none. Copy `disputes.md` into every `$WORK/<L>/`, then run phase `rebuttal` on all `res-<l>-1` at once with `$P/rebuttal.md` ({L}, {LETTERS}), expecting `$WORK/<L>/REBUTTAL.md`. Scrub to `$ROOT/research/<L>-rebuttal.md`; a missing reply becomes `（未回应）/ NO REPLY`. Stop every researcher.

**Judge pass 2.** Copy the scrubbed rebuttals into `$WORK/judge/`. Phase `judge-pass2` with `$P/judge-pass2.md` ({REBUTTALS}, {SECTIONS}, {LANG}), expecting `$WORK/judge/REPORT.md`. Copy `REPORT.md` to `$ROOT/`, and `reconciliation.md` and `disputes.md` to `$ROOT/research/`. Save the printed summary (`herdr agent read judge --lines 40`) to `$ORCH/summary.txt` before stopping the judge.

**Rank.** `$WORK/ranker/` gets `REPORT.md` and any merged list. Phase `ranking` with `$P/ranker.md`, expecting `$WORK/ranker/ranking.md`. Fill {LANG}, {CATEGORIES}, {EXTRA_INPUTS} (the merged list, or empty), {EDITION} = `strict`, and {ADMISSION_RULE} = "every row keeps a source link copied verbatim from REPORT.md; a row with no link cannot be ranked and is listed under the table".

**Verify.** `$WORK/verifier/` gets `REPORT.md` and `ranking.md`. Phase `verify` with `$P/verifier.md`, expecting `$WORK/verifier/ranking-verified.md`. Copy results to `$ROOT/research/`, `scrub.py --check` them, stop both sessions.

**Relaxed edition** (optional): the same pair again with {EDITION} = `relaxed` and {ADMISSION_RULE} = "an inline evidence grade suffices; unlinked rows are tagged". Both editions use the same file names, so save the strict outputs under another name in `$ROOT/research/` and delete them from the workspaces first.

**Build.** `$WORK/builder/` gets `REPORT.md`, `reconciliation.md` and the verified ranking files. Phase `html` with `$P/builder.md` ({LANGS}, {EDITION_SWITCH}, {RANKING_INPUTS}, {PUBLISH}), expecting `$WORK/builder/report.html`. Expect more than 50 KB and `data-lang` in it; copy to `$ROOT/report.html`. If publishing, read the artifact link from the pane before stopping the builder.

**Close.** `timeline.sh run - all done` → `metrics.py` → `report.py` → reconcile api-billed adapters against the provider console and note the difference → `rm -rf "$WORK"` → hand-off as in SKILL.md.
