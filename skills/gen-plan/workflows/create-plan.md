# Create Plan

1. Analyze Requirements - THINK HARD and parse the `USER_PROMPT` to understand the core problem and desired outcome
2. Explore Codebase - Understand existing patterns, architecture, relevant files, and prior specs to back-reference. Read `AI_DOCS` for AI/agent-facing documentation and `APP_DOCS` for application documentation to ground the plan.
3. Design Solution - Develop technical approach including architecture decisions and implementation strategy
4. Author Draft Plan - Fill `PLAN_TEMPLATE` (`SKILL_DIR/templates/plan-template.html`), replacing every `{{PLACEHOLDER}}` and repeating `<!-- repeat -->` blocks as needed. Populate Invariants (each with its enforcing check), Non-Goals & Scope Fence, and Known Deferrals honestly — these are what the panel and reviewer audit. Leave the `{{...IMAGE` slots as commented placeholders.
5. Perspective Panel - Run the subworkflow in `workflows/perspective-panel.md` against the draft. The planner's own confidence is the blind spot this step exists for — skip it ONLY when the `USER_PROMPT` explicitly says to (e.g. "quick plan, no panel").
6. Merge Challenges - Route every surviving panel challenge per the subworkflow's merge rules: into Invariants, Known Deferrals, or Questionables (lens-tagged). Record rejected/already-addressed challenges in the Notes decision log — one line each, no challenge disappears silently.
7. Surface Questionables - Add the planner's own accumulated doubts (from the chat phase and from planning) alongside the panel survivors. Each becomes a form field the reviewer answers. An empty section is legitimate — it signals confidence, not an omitted mode.
8. Generate Filename - Create a descriptive kebab-case filename based on the plan's main topic
9. Save - Write the plan to `PLAN_FILE` (image slots still as commented placeholders — the plan must exist on disk, and its name fixes `IMAGES_OUTPUT_DIR`, before images can be generated)
10. Generate Images - Run the Create sub-workflow in `workflows/image-generation.md` to fill the `{{...IMAGE` slots in the saved file. The backend comes from the skill's `.env` (`IMAGE_BACKEND`); with gen-image, all slots go into ONE batched render call (~1–2 min total, 10-min Bash timeout).
11. Report - Provide a summary of the plan's key components, the panel outcome (challenges raised / merged / rejected), and the images generated
12. Publish for Review - Put the plan in front of the human reviewer:
    - `source "$SKILL_DIR/.env"`; if `REVIEW_PAGES_SKILL_DIR` is unset → STOP and tell the user to set it in `$SKILL_DIR/.env`
    - Stage a scratch dir: copy the plan html → `index.html`, copy the `IMAGES_OUTPUT_DIR` (`<plan-name>/`) dir alongside — relative image paths already match. (publish.ts single-file mode uploads only that one file, so always publish the staged dir)
    - `bun "$REVIEW_PAGES_SKILL_DIR/tools/publish.ts" <scratch-dir> --key <plan-filename-without-.html> --title "<plan title>"` — omit `--namespace` (defaults to cwd basename lowercased). The key is permanent for this plan: every future republish reuses it so rounds accumulate.
    - Report the printed human review URL as the deliverable. Never fetch `/p/*` URLs yourself — that lane is human-only (email OTP); the verdict comes back via `workflows/review-plan.md`.
