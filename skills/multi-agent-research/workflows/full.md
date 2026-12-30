# Full workflow

Path names, and the five steps every prompt goes through, are in SKILL.md. Prefix every command with `RUN=<title>`. Fill a prompt's placeholders into a file under `$STATE/` and pass that file to `task.py send`, which refuses a prompt that still has a `{PLACEHOLDER}`.

briefs → smoke → seed → preflight → research (with merges between layers) → scrub → judge pass 1 → rebuttal → judge pass 2 → rank → verify → build → close

**Briefs.** Written from `templates/task-brief.md` into `$ROOT/prompts/tasks/`, one per independent sub-question, with dependencies stated. A brief that may not fit its timeout (an enumeration) also gets split halves in `$ROOT/prompts/tasks-split/`, named on its `Split on timeout:` line.

**Gate.** Capabilities check, smoke, seed, preflight, in that order; all must pass before the first research prompt.

**Research.** One dependency layer at a time. For every letter and every brief in the layer, `task.py research <LETTER> <brief file>`, and dispatch them all at once. A brief that times out is not retried: if it names split halves, run `task.py research` on each half for that letter, once; the partial file stays in `out/`. A letter that ends a brief in `failed` or `timeout` continues with what exists; note the gap.

**Merge**, when a later layer needs the union of the letters' answers (a brand list, say). Scrub each letter's file into `$ROOT/research/<L>/`, copy the results as `<L>.md` with the brief into `$WORK/merger/`, and send agent `merger` phase `merge` with `$P/merger.md` ({N}, {FILES}, {BRIEF}, {OUT}), EXPECT `<OUT>`. Copy `<OUT>` to `$ROOT/research/` and into every `$WORK/<L>/`.

**Scrub.** `scrub.py $WORK/<L>/out/<file> $ROOT/research/<L>/<file> <L>-<task>` per file. Concatenate in task order into `$ROOT/research/<L>.md` under `# T<n>` headings. A missing task gets `（未完成 / not delivered）`; a split brief the letter never needed gets `（未分配 / not assigned）`. `scrub.py --check $ROOT/research/*.md` must report 0 hits.

**Judge pass 1.** `$WORK/judge/` gets `tasks/` (plus any split briefs that ran) and the `<L>.md` files, nothing else. Send agent `judge` phase `judge-pass1` with `$P/judge-pass1.md` ({N}, {FILES}), EXPECT `disputes.md`. Copy `disputes.md` to `$ROOT/research/`, checking only that it is non-empty.

**Rebuttal**, one round, skipped when `disputes.md` says there are none. Copy `disputes.md` into every `$WORK/<L>/`. For each letter pick the agent of its first delivered brief and send it phase `rebuttal` with `$P/rebuttal.md` ({L}, {LETTERS}), EXPECT `REBUTTAL.md`; `send` returns that agent's thread, so the rebuttal continues the session that did the research. Scrub to `$ROOT/research/<L>-rebuttal.md`; a missing reply becomes `（未回应）/ NO REPLY`.

**Judge pass 2.** Copy the scrubbed rebuttals into `$WORK/judge/`. Send agent `judge` phase `judge-pass2` with `$P/judge-pass2.md` ({REBUTTALS}, {SECTIONS}, {LANG}), EXPECT `REPORT.md`; it goes to the judge's thread from pass 1. Copy `REPORT.md` to `$ROOT/`, and `reconciliation.md` and `disputes.md` to `$ROOT/research/`. Save the judge's final message, which is the `summary` in its completion notice, to `$ORCH/summary.txt`.

**Rank.** `$WORK/ranker/` gets `REPORT.md` and any merged list. Agent `ranker`, phase `ranking`, `$P/ranker.md`, EXPECT `ranking.md`. Fill {LANG}, {CATEGORIES}, {EXTRA_INPUTS} (the merged list, or empty), {EDITION} = `strict`, and {ADMISSION_RULE} = "every row keeps a source link copied verbatim from REPORT.md; a row with no link cannot be ranked and is listed under the table".

**Verify.** `$WORK/verifier/` gets `REPORT.md` and `ranking.md`. Agent `verifier`, phase `verify`, `$P/verifier.md`, EXPECT `ranking-verified.md`. Copy results to `$ROOT/research/` and `scrub.py --check` them.

**Relaxed edition** (optional): the same pair again with `--fresh`, {EDITION} = `relaxed` and {ADMISSION_RULE} = "an inline evidence grade suffices; unlinked rows are tagged". Both editions use the same file names, so save the strict outputs under another name in `$ROOT/research/` and delete them from the workspaces first.

**Build.** `$WORK/builder/` gets `REPORT.md`, `reconciliation.md` and the verified ranking files. Agent `builder`, phase `html`, `$P/builder.md` ({LANGS}, {EDITION_SWITCH}, {RANKING_INPUTS}, {PUBLISH}), EXPECT `report.html`. Expect more than 50 KB and `data-lang` in it; copy to `$ROOT/report.html`. If publishing, the artifact link is in the builder's final message.

**Close.** `timeline.sh run - all done` → `metrics.py` → `report.py` → `rm -rf "$WORK"` → hand-off as in SKILL.md. The child threads stay in T3 Code; nothing needs stopping.
