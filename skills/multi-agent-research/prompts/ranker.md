Work only inside your working directory; do not read, list, or write anything outside it, and do not use the web. Input: `REPORT.md` (the only content authority){EXTRA_INPUTS}. Write one file, `ranking.md`, in {LANG}.

Goal: ranked recommendation tables that a first-time reader can use in one minute, built strictly from what REPORT.md already says. Produce one table per category the report covers ({CATEGORIES}), each ranked 1→10 (stop short if fewer rows qualify and say why in one line under the table).

Columns: 排名 / rank | item | applicable band or use case | evidence grade | key facts | reference price | sub-scores (evidence / fit / price / availability) | total | basis (REPORT.md section + source link copied verbatim) | one-line reason.

Rubric (state it and the admission rule below verbatim at the top of the file, then apply them): each criterion scored 0–10, weighted evidence grade 40% / fit 30% / price 15% / availability 15%. Total = weighted sum, one decimal. Ties broken by evidence grade, then price. Show the sub-scores so the reader can re-weight.

Admission rule, {EDITION} edition: {ADMISSION_RULE}

Rules:
- Only items that appear in REPORT.md. No new items, numbers, or claims; every fact and price must be copied from REPORT.md, including its "unverified" marks.
- Use the report's own evidence-grade symbols or labels; do not invent a grade.
- Anything REPORT.md marks avoid must not appear; anything marked caution may appear only with the caveat in the reason column.
- Do not repeat one brand more than twice in a table unless the report gives distinct tested items.
- End with a short "方法与局限 / Method and limits" (max 10 lines).
- Do not describe the tools or models used anywhere; do not ask questions; do not edit the input files.
