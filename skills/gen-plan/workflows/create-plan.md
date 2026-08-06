# Create Plan

1. Analyze Requirements - THINK HARD and parse the `USER_PROMPT` to understand the core problem and desired outcome
2. Explore Codebase - Understand existing patterns, architecture, relevant files, and prior specs to back-reference. Read `AI_DOCS` for AI/agent-facing documentation and `APP_DOCS` for application documentation to ground the plan.
3. Design Solution - Develop technical approach including architecture decisions and implementation strategy
4. Author HTML Plan - Fill the `## Plan Template`, replacing every `{{PLACEHOLDER}}` and repeating `<!-- repeat -->` blocks as needed. Leave the `{{...IMAGE` slots as commented placeholders.
5. Surface Questionables - Populate the Questionables section with the agent's real accumulated doubts (from the chat phase and from planning). Each becomes a form field the reviewer answers. An empty section is legitimate — it signals confidence, not an omitted mode.
6. Generate Filename - Create a descriptive kebab-case filename based on the plan's main topic
7. Save - Write the plan to `PLAN_FILE` (image slots still as commented placeholders — the plan must exist on disk, and its name fixes `IMAGES_OUTPUT_DIR`, before images can be generated)
8. Generate Images - Run the Create sub-workflow in `workflows/image-generation.md` to fill the `{{...IMAGE` slots in the saved file. The backend comes from the skill's `.env` (`IMAGE_BACKEND`); with gen-image, all slots go into ONE batched render call (~1–2 min total, 10-min Bash timeout).
9. Report - Provide a summary of the plan's key components and the images generated
10. Publish for Review - Put the plan in front of the human reviewer:
    - `source "$SKILL_DIR/.env"`; if `REVIEW_PAGES_SKILL_DIR` is unset → STOP and tell the user to set it in `$SKILL_DIR/.env`
    - Stage a scratch dir: copy the plan html → `index.html`, copy the `IMAGES_OUTPUT_DIR` (`<plan-name>/`) dir alongside — relative image paths already match. (publish.ts single-file mode uploads only that one file, so always publish the staged dir)
    - `bun "$REVIEW_PAGES_SKILL_DIR/tools/publish.ts" <scratch-dir> --key <plan-filename-without-.html> --title "<plan title>"` — omit `--namespace` (defaults to cwd basename lowercased). The key is permanent for this plan: every future republish reuses it so rounds accumulate.
    - Report the printed human review URL as the deliverable. Never fetch `/p/*` URLs yourself — that lane is human-only (email OTP); the verdict comes back via `workflows/review-plan.md`.
