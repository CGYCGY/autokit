---
name: gen-plan
description: Creates, updates, reviews, and builds implementation plans as agent-facing markdown specs paired with a published human review page — invariants, multi-perspective challenge, project→answer→absorb review rounds with decision cards, and embedded images. Use when user asks to "create a plan", "plan this feature", "spec this work", "design an implementation", "update the plan", "collect the review", "check the review verdict", or "build the plan".
argument-hint: "[user-prompt]"
---

# Gen Plan

## Purpose

Author, review, and execute implementation plans. Each plan is a folder: `plan.md` + `docs/` are the agent-facing canonical spec the build trifecta (builder, tester, reviewer) executes; `review/` is the human-facing bridge — a published decision page driven through project→answer→absorb rounds until aligned.

## Variables

USER_PROMPT: $ARGUMENTS
SKILL_DIR: ${CLAUDE_SKILL_DIR}
PLAN_OUTPUT_DIRECTORY: `specs/`
PLAN_DIR: `PLAN_OUTPUT_DIRECTORY/<descriptive-kebab-name>/`
PLAN_FILE: `PLAN_DIR/plan.md` — canonical build plan, markdown, agent-facing
DOCS_DIR: `PLAN_DIR/docs/` — supporting detail: research, flow contracts, constraints
REVIEW_DIR: `PLAN_DIR/review/` — `index.html` (current round page), `images/`, `rounds/` (closed rounds, immutable: `round-N.html` + `round-N.answers.json`)
METRICS_FILE: `PLAN_DIR/metrics.jsonl` — append-only agent working-time log, one line per stage; history lane, never published
IMAGES_OUTPUT_DIR: `REVIEW_DIR/images/`
PLAN_TEMPLATE: `SKILL_DIR/templates/plan-template.md`
REVIEW_TEMPLATE: `SKILL_DIR/templates/review-template.html`
AI_DOCS: `AI_DOCS/`
APP_DOCS: `APP_DOCS/`
CONFIG: `SKILL_DIR/.env` — sourced by workflows (`IMAGE_BACKEND`, `GEN_IMAGE_DIR`, `REVIEW_PAGES_SKILL_DIR`, `OPENAI_API_KEY`)

## Instructions

- IMPORTANT: If no `USER_PROMPT` is provided, stop and ask the user to provide it
- If `CONFIG` is missing, copy `SKILL_DIR/.env.example` to `SKILL_DIR/.env` and ask the user to fill it before running any workflow that needs it
- Analyze the `USER_PROMPT` requirements and think deeply (ultrathink) about the approach; explore the codebase, `AI_DOCS`, `APP_DOCS`, and prior specs before authoring
- Two audiences, one bridge: the human reviewer is PM + tech lead — owns direction and sign-off, never implementation detail. `PLAN_FILE` and `DOCS_DIR` are internal working material for the agent and its build teammates; the published review page is the ONLY channel to the human, and `plan.md`/`docs/` are NEVER published
- Contract altitude on the review page: every sentence states behavior observable at the system boundary, a cost or risk to the reviewer, or a decision — never mechanism. Name no class, method, column, cache key, or lock. The page is always projected from `plan.md` + `docs/`, never independently authored
- FACT not history: `plan.md` and `docs/` state present-tense current truth only — no metadata headers, no amendments, no dated log entries. Rationale-as-constraint stays ("single-shot because re-auth is near-instant"); who/when/was dies. History lives in exactly two places: `review/rounds/` and git (`METRICS_FILE` is a third, but carries only timing, never content)
- Four sections are UNCONDITIONAL in `plan.md` — never dropped; an empty one is a signal, not an omission:
  - **Invariants** — "never true / always holds" statements. Every invariant names its enforcing check and MUST reappear in a phase Testing Strategy or the global Validation Commands; an unenforced invariant is a plan defect
  - **Non-Goals & Scope Fence** — target branch, touched surfaces, out-of-scope decisions. The build must not cross it
  - **Known Deferrals** — consciously-accepted gaps, each with a follow-up ticket id or "pending". A deferral is a decision awaiting sign-off, not a doubt; reviewer approval is sign-off on this list
  - **Open Questions** — REAL unresolved doubts only: the planner's own plus perspective-panel survivors (lens-tagged), never invented generic questions; empty signals confidence. Each becomes a decision card on the review page
- No decision is ever silent: decisions made without asking surface on the review page where the reviewer challenges them via decision cards and notes; every rejected or already-addressed panel challenge gets a one-line present-tense fact note in `plan.md`'s Notes
- Images are human-only: they live in `IMAGES_OUTPUT_DIR` and are referenced only by the review page. Agents never read images — when the plan needs structure, use a mermaid block or table in `plan.md`
- `plan.md` must be detailed enough that another developer or agent could implement from it alone; include code or pseudo-code for complex parts; consider edge cases, error handling, and scalability. Task status markers `[]`/`[wip]`/`[x]`/`[f]` drive the build
- Name `PLAN_DIR` with a descriptive kebab-case name; it is also the permanent review-pages publish key across all rounds
- Timing: workflows append `{"stage":"<name>","start":"<iso>","end":"<iso>"}` lines to `METRICS_FILE`, stamping with `date -Iseconds` at the points each workflow names. Spans cover agent working time only — human review wait falls between workflow runs and never lands inside a span. Agents never read `METRICS_FILE` for build context; it exists for the human's stage-time analysis

## Tools

### generate-image
- **Run:** `uv run "${CLAUDE_SKILL_DIR}/tools/generate_gpt_image.py" "<prompt>" <output.png> --size 1536x1024 --quality high`
- **Args:** `prompt (string, required)`, `output-path (string, required)`, `--size (string, optional)`, `--quality (string, optional)`
- **Does:** Renders one image via the OpenAI API (API-credit billed; reads `OPENAI_API_KEY` from `CONFIG` itself)
- **Triggers:** called by the Image Generation subworkflow when `IMAGE_BACKEND=openai-api`

### edit-image
- **Run:** `uv run "${CLAUDE_SKILL_DIR}/tools/edit_gpt_image.py" "<instruction>" <output.png> <input.png> --size 1536x1024 --quality high`
- **Args:** `instruction (string, required)`, `output-path (string, required)`, `input-path (string, required)`, `--size (string, optional)`, `--quality (string, optional)`
- **Does:** Edits an existing image via the OpenAI API (API-credit billed)
- **Triggers:** called by the Image Generation subworkflow when `IMAGE_BACKEND=openai-api`

## Cookbook

### Create Plan
- **IF:** The prompt asks to plan, spec, or design new work and no existing plan is referenced
- **THEN:** **Read:** `workflows/create-plan.md`
- **EXAMPLES:** "plan this feature", "create a plan for the reaper change", "spec this ticket"

### Update Plan
- **IF:** The prompt asks to change, extend, or revise the content of an existing plan
- **THEN:** **Read:** `workflows/update-plan.md`
- **EXAMPLES:** "update the plan to cover X", "revise phase 2 of the plan"

### Review Plan
- **IF:** The prompt asks to collect the review answers, check whether the reviewer responded, or run the next review round
- **THEN:** **Read:** `workflows/review-plan.md`
- **EXAMPLES:** "collect the review", "did the reviewer answer?", "run the next review round"

### Build Plan
- **IF:** The prompt asks to implement, execute, or carry out the work described in an existing plan
- **THEN:** **Read:** `workflows/build-plan.md`
- **EXAMPLES:** "build the plan", "implement specs/mas-reaper-fix/"

## Supporting Files

Subworkflows (called by the routes above, never routed directly from the `USER_PROMPT`):
- `workflows/perspective-panel.md` — independent lens agents challenge the draft `plan.md`; called by Create Plan and by Review Plan on material approach changes
- `workflows/image-generation.md` — fills or refreshes the review page's images; called by Create Plan, Update Plan, and Review Plan (delta-render)

Other:
- `templates/plan-template.md` — the agent-facing spec template (four unconditional sections, phases, status markers)
- `templates/review-template.html` — the human-facing review page (contract-altitude sections, decision cards, approve/revise submit)
- `tools/` — bundled OpenAI image scripts (see Tools)

## Report

- Create: `PLAN_DIR` path, sections and images generated, open-question count by source (own vs panel lens), and the human review URL as the deliverable
- Review: round number, verdict (approve/revise), decisions absorbed vs still open, and the next-round URL or build-eligible status
- Build: per-phase task status, tester and reviewer findings with their dispositions, and any `[f]` failures needing attention
