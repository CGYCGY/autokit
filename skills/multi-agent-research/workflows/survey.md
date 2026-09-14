# Survey workflow (cheaper, weaker): research → merge → rank → verify → build

Same as `workflows/full.md` steps 0, 1, 2, 6, 7, 8 with these differences:
- No judge and no rebuttal. Contradictions between researchers are NOT adjudicated; the ranker sees the four scrubbed reports concatenated as `REPORT.md` sections `## A` … `## D` instead of a judged report.
- The ranker prompt gets an extra line: "Where two reports disagree on a fact, keep both values in the cell separated by ` / ` and mark the row `未裁决 / unadjudicated`."
- The builder prompt gets `{EDITION_SWITCH}` = "a visible banner at the top: 'Survey edition: independent researchers, disagreements not adjudicated'".
- Hand-off must say in the first line that this is a survey, not a verified ranking.

Expected saving vs full on a run the size of 2026-09-12: judge + rebuttal ≈ 37% of notional cost and ≈ 2 h of wall time. Use for orientation on a new topic or when a full run will follow.
