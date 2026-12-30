# Add ranked tables, or a second edition, to a finished run

No new research. Use the finished run's title (or `ROOT=<dir>` for a run stored elsewhere).

1. `preflight.sh`; a mapping WARN is fine, since no letters are involved. The run still uses its own `$ORCH/config.json` snapshot. If its model flags are out of date, edit them there, knowing that `metrics.py` prices by adapter and will re-price that adapter's original phases too.
2. Rank, Verify and Build from `workflows/full.md`. Give the builder the current page as `report-prev.html` and name it in {RANKING_INPUTS} as the page to extend; use `--fresh` on all three sends, since the run's old threads belong to the first edition.
3. For a relaxed edition, run the relaxed pair and give the builder both verified files, with {EDITION_SWITCH} = "a strict/relaxed segmented control in the header next to language and theme, default strict, remembered in localStorage".
4. `metrics.py`, `report.py`, `rm -rf "$WORK"`. Cost and agent time include the new phases; `elapsed` still ends at the original `run - all done`.

An item that REPORT.md endorses without an inline evidence grade is admitted by neither edition. Fix the report, not the rule.
