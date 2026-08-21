# Create Plan

Produce `PLAN_DIR` — `plan.md` + `docs/` for agents, `review/` for the human — and hand the human one URL.

1. Analyze Requirements - Capture `date -Iseconds` as this run's START. THINK HARD and parse the `USER_PROMPT` to understand the core problem and desired outcome
2. Explore Codebase - Understand existing patterns, architecture, relevant files, and prior specs under `PLAN_OUTPUT_DIRECTORY` to back-reference. Read `AI_DOCS` for AI/agent-facing documentation and `APP_DOCS` for application documentation to ground the plan.
3. Design Solution - Develop technical approach including architecture decisions and implementation strategy
4. Name the Plan - Pick a descriptive kebab-case `<plan-name>` from the plan's main topic. It fixes `PLAN_DIR` AND is the permanent review-pages publish key for every round of this plan — choose it once, never rename it.
5. Author `PLAN_FILE` - Fill `PLAN_TEMPLATE`, replacing every `{{PLACEHOLDER}}` and repeating `<!-- repeat -->` blocks as needed. Populate Invariants (each naming its enforcing check), Non-Goals & Scope Fence, and Known Deferrals honestly — these are what the panel and the reviewer audit. Status markers (`[]` idle · `[wip]` · `[x]` · `[f]`) start as `[]`.
6. Author `DOCS_DIR` - Split supporting detail out of `plan.md` into `DOCS_DIR/<topic>.md` when it is reference material rather than build instruction: research findings, flow contracts, data shapes, external constraints. `plan.md` links them by relative path. Skip the folder entirely if there is nothing to split.
7. Write FACT, not history - `plan.md` and every `docs/` file state present-tense current truth only. No metadata header, no Amendments section, no dated or attributed entries anywhere. Rationale-as-constraint IS fact and stays ("single-shot because re-auth is near-instant"); who/when/was-changed-from is history and lives only in `REVIEW_DIR/rounds/` and git.
8. Perspective Panel - Run the subworkflow in `workflows/perspective-panel.md` against the draft. The planner's own confidence is the blind spot this step exists for — skip it ONLY when the `USER_PROMPT` explicitly says to (e.g. "quick plan, no panel").
9. Merge Challenges - Route every surviving panel challenge per the subworkflow's merge rules: into Invariants, Known Deferrals, or Open Questions (lens-tagged). Record rejected/already-addressed challenges in `plan.md`'s Notes as one-line present-tense facts (challenge → disposition → why) — no challenge disappears silently, and no note carries a date or an actor.
10. Surface Open Questions - Add the planner's own accumulated doubts (from the chat phase and from planning) alongside the panel survivors. Each becomes one decision card on the review page. An empty section is legitimate — it signals confidence, not an omitted mode.
11. Project the Review Page - Run the Project sub-workflow below to write `REVIEW_DIR/index.html`.
12. Generate Images - Run the Create sub-workflow in `workflows/image-generation.md`; its slots come from the projection you just wrote, and its output goes to `IMAGES_OUTPUT_DIR`. The backend comes from `CONFIG` (`IMAGE_BACKEND`); with gen-image, all slots go into ONE batched render call (~1–2 min total, 10-min Bash timeout).
13. Publish - Run the Publish sub-workflow below.
14. Report - Append `{"stage":"create-plan","start":START,"end":<date -Iseconds now>}` to `METRICS_FILE`. The review URL is the deliverable. Also report: `PLAN_DIR` path, the `docs/` files written, the panel outcome (challenges raised / merged per destination / rejected), the open-question count, and the images generated.

## Project

Generate `REVIEW_DIR/index.html` from `PLAN_FILE` + `DOCS_DIR` by filling `REVIEW_TEMPLATE`. Same procedure for round 1 and every re-projection.

1. Altitude — the hard rule. Every sentence on the review page must state behavior observable at the system boundary, a cost or risk to the reviewer, or a decision — never mechanism. Name no class, method, column, cache key, or lock. A sentence that fails this test is either rewritten as a consequence or dropped.
2. Derived, never authored. Every claim on the page traces to a line in `plan.md` or `docs/`. Never write the page from your own memory of the design and never state on the page anything the plan does not say — a page authored independently drifts from the spec it is supposed to represent.
3. Budget forces selection. The lede states the workload up front ("N pictures, M decisions") and the usage contract ("agree fast, only stop where you disagree"). Typical page: ~5–7 pictures. If the count is climbing, cut — detail belongs in `docs/`, which the human never opens.
4. Plan section - a contract-altitude walk of what will exist: request in, responses out, typed error codes, states, observable behavior. Images REPLACE paragraphs here, one caption line each. Fill every figure's `src` with its concrete relative path (`images/<descriptive-name>.png`) even though the file does not exist yet — a src whose file is missing IS the image slot `workflows/image-generation.md` fills.
5. Scope section - what it ISN'T: non-goals and Known Deferrals phrased as consequences to the reviewer ("disconnect won't work until ACC-006D"), not as implementation rationale.
6. Decisions section - one decision card per Open Question in `plan.md`, each with a stable question id, options carrying a one-line consequence, the recommended option pre-checked, and a lens tag where a perspective-panel finding raised it. A card is answered by a choice OR a note — say so on the card.
7. Round 2+ only - emit the settled-recap card above the decision cards: each previously-closed question with the decision that closed it, compressed.
8. Self-contained - all CSS/JS inline, image `src`s relative (`images/<file>`), no external assets; only the review-pages same-origin `state`/`submit` fetches.

## Publish

1. `source "$CONFIG"`; if `REVIEW_PAGES_SKILL_DIR` is unset → STOP and tell the user to set it in `CONFIG`.
2. Stage a scratch dir containing ONLY `REVIEW_DIR/index.html` (as `index.html`) and the `IMAGES_OUTPUT_DIR` directory as `images/` — the page's relative `images/...` srcs already match. NEVER stage `rounds/`, `plan.md`, or `docs/`: the review page is the only thing the human is meant to read, and publish.ts uploads whatever is in the dir.
3. `bun "$REVIEW_PAGES_SKILL_DIR/tools/publish.ts" <scratch-dir> --key <plan-name> --title "<plan title>"` — omit `--namespace` (defaults to cwd basename lowercased). The key is permanent for this plan: every future republish reuses it, which bumps the round and unlocks the page.
4. Report the printed human review URL. Never fetch `/p/*` URLs yourself — that lane is human-only (email OTP); answers come back via `workflows/review-plan.md`.
