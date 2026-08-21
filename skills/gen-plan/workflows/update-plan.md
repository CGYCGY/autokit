# Update Plan

Direct edits to a plan that do NOT come from a review answer (those go through `workflows/review-plan.md`).

1. Identify the Plan - Capture `date -Iseconds` as this run's START. From the `USER_PROMPT`, locate the target `PLAN_DIR` under `PLAN_OUTPUT_DIRECTORY`; if ambiguous, ask which one
2. Scope the Change - THINK HARD about exactly what the prompt asks to change, extend, or revise; keep the edit surgical and touch only the affected sections of `PLAN_FILE` or the affected `DOCS_DIR` file
3. Apply the Change - Edit in place, preserving existing structure and section contracts. Write present-tense fact: state what is now true and the why-as-constraint. Never append a metadata entry, an amendment, a dated note, or a "changed from X" aside — `plan.md` and `docs/` carry no history; git and `REVIEW_DIR/rounds/` do.
4. Keep the four unconditional sections honest - If the change adds a hard constraint it becomes an Invariant with a named enforcing check; a consciously-accepted gap becomes a Known Deferral with a ticket id or "pending"; a decision only the human can make becomes an Open Question. Redraw the Non-Goals & Scope Fence when the change moves the boundary.
5. Refresh the live round - A round is live when `REVIEW_DIR/index.html` exists and the human has not answered it: check with `bun "$REVIEW_PAGES_SKILL_DIR/tools/answer.ts" <plan-name>` (no `--lock`) after `source "$CONFIG"`. Exit 2 = live → re-project per the Project sub-workflow in `workflows/create-plan.md` and republish the SAME key per its Publish sub-workflow, so the human is never reading a stale page. An answer already waiting = NOT live: stop and route the user to `workflows/review-plan.md` first — republishing bumps the round and would strand the unread answer.
6. Report - Append `{"stage":"update-plan","start":START,"end":<date -Iseconds now>}` to `METRICS_FILE`. Summarize what changed, which files were touched, and the republished review URL if a round was live
