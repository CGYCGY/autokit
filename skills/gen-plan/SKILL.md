---
name: gen-plan
description: Creates, updates, reviews, and builds HTML-first engineering implementation plans with invariants, multi-perspective challenge, human review rounds, and embedded images. Use when user asks to "create a plan", "plan this feature", "spec this work", "design an implementation", "update the plan", "collect the review", "check the review verdict", or "build the plan".
argument-hint: "[user-prompt]"
---

# Gen Plan

## Purpose

Author, review, and execute HTML-first implementation plans: each plan is a single self-contained `.html` page published for round-based human review, then consumed by the agent trifecta (engineer, team, AI agents) to build.

## Variables

USER_PROMPT: $ARGUMENTS
SKILL_DIR: ${CLAUDE_SKILL_DIR}
PLAN_OUTPUT_DIRECTORY: `specs/`
PLAN_FILE: `PLAN_OUTPUT_DIRECTORY/<descriptive-kebab-name>.html`
IMAGES_OUTPUT_DIR: `PLAN_OUTPUT_DIRECTORY/<plan-name>/`
PLAN_TEMPLATE: `SKILL_DIR/templates/plan-template.html`
AI_DOCS: `AI_DOCS/`
APP_DOCS: `APP_DOCS/`
CONFIG: `SKILL_DIR/.env` — sourced by workflows (`IMAGE_BACKEND`, `GEN_IMAGE_DIR`, `REVIEW_PAGES_SKILL_DIR`, `OPENAI_API_KEY`)

## Instructions

- IMPORTANT: If no `USER_PROMPT` is provided, stop and ask the user to provide it
- If `CONFIG` is missing, copy `SKILL_DIR/.env.example` to `SKILL_DIR/.env` and ask the user to fill it before running any workflow that needs it
- Analyze the `USER_PROMPT` requirements and think deeply (ultrathink) about the approach; explore the codebase, `AI_DOCS`, `APP_DOCS`, and prior specs before authoring
- The plan is HTML-first: fill `PLAN_TEMPLATE`. Replace EVERY `{{...}}` placeholder — no `{{}}` token survives in the final file. Duplicate `<!-- repeat -->` blocks as needed and delete the markers. Keep the document self-contained: all CSS in the single `<style>`, all JS in the single inline `<script>`, no external assets (the review panel's same-origin relative `state`/`submit` fetches are allowed)
- Four sections are UNCONDITIONAL — never dropped; an empty one is a signal, not an omission:
  - **Invariants** — "never true / always holds" statements. Every invariant names its enforcing check and MUST reappear in a phase Testing Strategy or the global Validation Commands; an unenforced invariant is a plan defect
  - **Non-Goals & Scope Fence** — target branch, touched surfaces, out-of-scope decisions. The build must not cross it
  - **Known Deferrals** — consciously-accepted gaps, each with a follow-up ticket id or "pending". A deferral is a decision awaiting sign-off, not a doubt; reviewer approval of the plan is sign-off on this list
  - **Questionables** — REAL unresolved doubts only: the planner's own plus perspective-panel survivors (lens-tagged), never invented generic questions; empty signals confidence
- No decision is ever silent: decisions made without asking live in the plan body where the reviewer challenges them via verdict/notes; every rejected or already-addressed panel challenge gets one line in the Notes decision log
- Maintain a synced visual identity: the `:root` tokens define palette/typography and every embedded image must match them. Images are professional and focused — one or two core ideas, under 10 total words of text, built for professional software engineers. Embed via the `{{...IMAGE}}` slots; during Create leave them as commented placeholders for the Image Generation subworkflow to fill
- Populate the metadata header (`created`, `modified`, `commits`, `agent`, `session`, back/forward refs); every field except `CREATED_ISO` is an append-only comma-separated list — never overwrite or remove entries
- Plans must be detailed enough that another developer or agent could implement from them alone; include code or pseudo-code for complex parts; consider edge cases, error handling, and scalability
- Save to `PLAN_FILE` with a descriptive kebab-case filename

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

### Update References
- **IF:** The prompt asks to refresh plan metadata or back/forward references (created, modified, commits, agent, session)
- **THEN:** **Read:** `workflows/update-references.md`
- **EXAMPLES:** "link this plan to the auth spec", "refresh the plan's metadata"

### Review Plan
- **IF:** The prompt asks to collect the review verdict, check whether the reviewer responded, or run the next review round
- **THEN:** **Read:** `workflows/review-plan.md`
- **EXAMPLES:** "collect the review", "did the reviewer answer?", "run the next review round"

### Build Plan
- **IF:** The prompt asks to implement, execute, or carry out the work described in an existing plan
- **THEN:** **Read:** `workflows/build-plan.md`
- **EXAMPLES:** "build the plan", "implement specs/mas-reaper-fix.html"

## Supporting Files

Subworkflows (called by the routes above, never routed directly from the `USER_PROMPT`):
- `workflows/perspective-panel.md` — independent lens agents challenge the draft plan; called by Create Plan and by Review Plan on major revision rounds
- `workflows/image-generation.md` — fills or refreshes embedded plan images; called by Create Plan and Update Plan

Other:
- `templates/plan-template.html` — the full plan page template (structure, section contracts, review-panel script)
- `tools/` — bundled OpenAI image scripts (see Tools)

## Report

- Create: plan file path, sections and images generated, questionables count by source (own vs panel lens), and the human review URL as the deliverable
- Review: round number, verdict, and what was revised or resolved
- Build: per-phase task status, tester and reviewer findings with their dispositions, and any `[f]` failures needing attention
