# Add-on: ranked tables on an existing REPORT.md (no new research)

Use when a finished run needs top-N tables or a second edition of them. Takes the run title.
1. `export RUN=<title>` (the finished run under `runs/`; for the legacy project-root run `export ROOT=<project root>` instead); `bash $T/preflight.sh` (mapping WARN is fine: no letters involved).
2. `mkdir -p $WORK/ranker $WORK/verifier $WORK/builder`; copy `REPORT.md` (+ any merged list) into ranker and verifier; copy the current `report.html` into builder.
3. Steps 6 and 7 of `workflows/full.md`. Ranker and verifier must be different adapters (config roles). For a relaxed edition, run the pair a second time with the relaxed admission rule and give the builder both verified files plus `{EDITION_SWITCH}` = "a strict/relaxed segmented control in the header next to language and theme, default strict, remembered in localStorage".
4. `metrics.py` and `report.py` recompute the totals; `rm -rf "$WORK"`.
Known limit: an item REPORT.md endorses without an inline evidence grade is admitted by neither edition. Fix the report, not the rule.
