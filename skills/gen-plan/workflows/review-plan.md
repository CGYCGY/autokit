# Review Plan

Close one review round: collect the human's answers, archive the round, absorb the answers into the plan, and either re-project the next round or declare the plan build-eligible.

1. Config - Capture `date -Iseconds` as this run's START. `source "$CONFIG"`; if `REVIEW_PAGES_SKILL_DIR` is unset → STOP and tell the user to set it in `CONFIG`
2. Resolve Plan - `<plan-name>` = the `PLAN_DIR` folder name = the review key. If the `USER_PROMPT` doesn't identify a single plan under `PLAN_OUTPUT_DIRECTORY`, ask the user which one.
3. Collect - `bun "$REVIEW_PAGES_SKILL_DIR/tools/answer.ts" <plan-name> --lock` (add `--wait <seconds>` only when the user says to wait). Exit 2 = no answer yet and nothing was locked → report "no answer yet" and stop. Never fetch the `/p/*` page yourself — machine reads go through answer.ts only.
4. Read the answer JSON - `{"verdict": "approve"|"revise", "decisions": {"<question-id>": {"choice": "<option-value>"|null, "note": "<text>"}}, "freeform": "<text>"}`. A decision counts as ANSWERED when it carries a choice OR a non-empty note — a note alone is a full answer and may override the option it sits under. Unanswered decisions stay open.
5. Archive the Round - N = the round number answer.ts reports for the answer just locked. Copy the outgoing `REVIEW_DIR/index.html` → `REVIEW_DIR/rounds/round-N.html` and the raw answer JSON → `REVIEW_DIR/rounds/round-N.answers.json`. `rounds/` is immutable — append only, never edit a past round.
6. Absorb - Run the Absorb sub-workflow below. Do this on EVERY round, `approve` included, before anything else — round N+1 is projected from the updated plan, and an approve verdict can still carry notes that change it.
7. Branch on `verdict`: `revise` → step 8. `approve` → step 11.
8. Re-panel on material change - If absorbing changed the plan's approach materially (new phases, changed invariants, redrawn scope fence — not wording tweaks), re-run `workflows/perspective-panel.md` against the revised plan before republishing; merge per its rules.
9. Re-project - Run the Project sub-workflow in `workflows/create-plan.md` to regenerate `REVIEW_DIR/index.html`. Round 2+ pages carry the settled-recap card. A projection with ZERO open decision cards still ships as a round: approval is the human's explicit act, never inferred — a `revise` verdict is never promoted to approval on their behalf, and build-plan's gate needs a locked `approve`. With nothing open, the page's Approve button is already enabled; report the round as "everything settled — one-click Approve awaits".
10. Next Round:
    - Delta-render images - regenerate or edit ONLY images whose section's meaning changed, in ONE batched spec per `workflows/image-generation.md`. Unchanged images keep their files — a re-render of the same prompt drifts visually and wastes quota.
    - Republish the SAME key via the Publish sub-workflow in `workflows/create-plan.md` — republishing bumps the round and unlocks the page; never mint a new key for a revision
    - Append `{"stage":"review-round-N","start":START,"end":<date -Iseconds now>}` to `METRICS_FILE` (N = the round just closed). A "no answer yet" exit records nothing — only a closed round is a span, so human deliberation time never lands in the log
    - Report the review URL for the next round, plus what was absorbed and what remains open
11. Aligned - Append `{"stage":"review-round-N","start":START,"end":<date -Iseconds now>}` to `METRICS_FILE` (N = the round just closed). STOP. Report: the plan is aligned and build-eligible, and tell the user to start the build in a NEW session with `gen-plan build <PLAN_DIR>` — then END THE TURN. An `approve` verdict (or the user saying "approved") is sign-off on the plan, never a build request; NEVER enter `workflows/build-plan.md` from this workflow, no matter how the approval was phrased. The build runs cold on purpose: `plan.md` + `docs/` must carry everything, and this planning context — full of rejected alternatives and review chatter — would contaminate the builder. Write no approval record into `plan.md` — the locked answer in `REVIEW_DIR/rounds/` IS the record, and build-plan re-reads it through answer.ts.
12. History - When the user asks what an earlier round said, read it with `answer.ts <plan-name> --round <n>` (no `--lock`), or open `REVIEW_DIR/rounds/round-<n>.html`.

## Absorb

Fold every answered decision back into `PLAN_FILE` and `DOCS_DIR` as PRESENT-TENSE FACT: what is now true, plus the why as a constraint. Never write a date, an actor, a round number, or "changed from" phrasing into the plan — that history lives in `REVIEW_DIR/rounds/` and git.

1. For each answered decision, route by what the answer does:
   - Accepts a gap → move it to **Known Deferrals** with a ticket id, or "pending" only when the answer explicitly accepts it staying pending
   - Imposes a constraint → make it an **Invariant** with a named enforcing check, added to a phase Testing Strategy or the global Validation Commands
   - Otherwise → fold it into the section it belongs to (phase task, scope fence, flow contract, a `docs/` file), stated as the thing the plan now does
2. Delete the Open Question once absorbed. It is settled; the settled-recap card on the next projection is where the human sees it.
3. Unanswered decisions stay in Open Questions verbatim. Partial answers are normal — absorb what was answered, keep the rest open.
4. `freeform` is input like any other: apply it surgically per `workflows/update-plan.md` conventions.
5. An answer may open NEW questions (a chosen option that needs its own decision). Add them to Open Questions — that is why absorb runs every round rather than once at the end.
