# Survey workflow

`workflows/full.md` without judge and rebuttal. Contradictions between researchers are not adjudicated, so it suits orientation on a new topic or the step before a full run. On the 2026-09-12 run, judge and rebuttal were about 37% of notional cost and about 2 h of wall time.

Differences:
- `REPORT.md` is the scrubbed reports concatenated as sections `## A` … `## D`. There is no `reconciliation.md`, so take it out of the filled builder prompt, and no `summary.txt` for the hand-off.
- Ranker prompt gets an extra line: "Where two reports disagree on a fact, keep both values in the cell separated by ` / ` and mark the row `未裁决 / unadjudicated`."
- Builder's {EDITION_SWITCH} = "a visible banner at the top: 'Survey edition: independent researchers, disagreements not adjudicated'".
- The hand-off opens with "Survey edition: disagreements between researchers were not adjudicated."
