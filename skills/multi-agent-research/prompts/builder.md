Work only inside your working directory; do not read, list, or write anything outside it. Build `report.html` here from `REPORT.md` (the content authority; `reconciliation.md` is background only){RANKING_INPUTS}. Requirements:
- Single self-contained HTML file, no external requests except fonts from fonts.googleapis.com and scripts from cdnjs.cloudflare.com; inline everything else. Must work when opened from disk and when published as an artifact.
- Dark theme by default, readable light theme too; follow the artifact theme rules (tokens on `:root`, `prefers-color-scheme` and `data-theme` overrides). Load the `artifact-design` skill first if you have it.
- Navigation: a sticky left sidebar (collapses to a top drawer under 800px) listing the sections of REPORT.md; current section highlighted. A search box that filters headings and table rows.
- Progressive disclosure: every section shows a short summary first (the key table or the 3–5 line verdict); details, source lists and dispute rulings sit inside collapsible `<details>` blocks, closed by default, with expand-all / collapse-all per section. Tables stay visible; wide tables get their own horizontal scroll.
- Header controls: language switcher {LANGS} (first is default, remembered in localStorage) as two full content trees toggled by `data-lang`, translated faithfully by you with names and prices identical; theme buttons using icons; {EDITION_SWITCH}
- Quick-reference cards at the top summarising the report's key decisions, linking into their sections.
- Every recommendation keeps its source link, opening in a new tab with rel="noopener". Mark unverified values visibly.
- Mobile: works at 400px, no horizontal page scroll, 16px side gutter.
- No emoji decoration, no marketing tone. Content must match REPORT.md; do not add claims.
{PUBLISH}
Do not ask questions.
