# Review Plan

Collect the human verdict for a published plan and drive the round loop until approval.

1. Config - `source "$SKILL_DIR/.env"`; if `REVIEW_PAGES_SKILL_DIR` is unset → STOP and tell the user to set it in `$SKILL_DIR/.env`
2. Resolve Key - key = the plan's kebab filename without `.html`. If the `USER_PROMPT` doesn't identify a single plan in `PLAN_OUTPUT_DIRECTORY`, ask the user which one.
3. Collect - `bun "$REVIEW_PAGES_SKILL_DIR/tools/answer.ts" <key> --lock` (add `--wait <seconds>` only when the user says to wait). Exit 2 = no answer yet and nothing was locked → report "no answer yet" and stop. Never fetch the `/p/*` page yourself — machine reads go through answer.ts only.
4. Branch on `verdict` in the answer JSON `{verdict: "approve"|"needs-work", notes, questionables: {<question-id>: <text>}}`:
   - `needs-work` → step 5. `approve` → step 6.
5. Revision Round:
   - Treat `notes` + each `questionables` answer as the revision input; apply per `workflows/update-plan.md` conventions: surgical edits to affected sections, append metadata (`modified`, agent, session), append an Amendments entry citing the round and what the reviewer asked
   - If the revision changes the plan's approach materially (new phases, changed invariants, redrawn scope fence — not wording tweaks), re-run `workflows/perspective-panel.md` against the revised draft before republishing; merge per its rules
   - Resolve answered questionables: record the human's decision in the plan and drop questions that are now settled. An answer that accepts a gap moves it to Known Deferrals (ticket id, or "pending" explicitly accepted in the answer); one that imposes a constraint becomes an Invariant with an enforcing check.
   - Delta-render images - regenerate or edit ONLY images whose section's meaning changed, in ONE batched spec per `workflows/image-generation.md`. Unchanged images keep their files — a re-render of the same prompt drifts visually and wastes quota.
   - Republish the SAME key (re-stage scratch dir as in `workflows/create-plan.md` step 12) — republishing bumps the round and unlocks the page; never mint a new key for a revision
   - Report the review URL for the next round
6. Approval:
   - Append an approval entry to Amendments (round number, ISO timestamp) and append metadata (`modified`, agent, session)
   - Report: plan is final and build-eligible
7. History - When the user asks what an earlier round said, read it with `answer.ts <key> --round <n>` (no `--lock`).
