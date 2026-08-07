# Build Plan

Task status markers: `[]` idle · `[wip]` in progress · `[x]` complete · `[f]` failed. They live in `PLAN_FILE`; read and write them there.

Role separation is mandatory: the context that implements never authors its own verification. Independence comes from separate agent contexts — a builder that also writes the tests inherits its own rationalizations and produces tests that confirm the code instead of challenging the contract. Role-playing both in one context does not count.

1. Locate the Plan - From the `USER_PROMPT`, resolve the target `PLAN_DIR` and its `PLAN_FILE` (`PLAN_DIR/plan.md`); if no path is given, infer the most likely plan from `PLAN_OUTPUT_DIRECTORY` and confirm before building
2. Review Gate - `source "$CONFIG"`, then `bun "$REVIEW_PAGES_SKILL_DIR/tools/answer.ts" <plan-name> --lock` (`<plan-name>` = the `PLAN_DIR` folder name). Proceed ONLY on a locked `verdict: "approve"`. Exit 2 (no answer) or `verdict: "revise"` → STOP and report; route the user to `workflows/review-plan.md`. Skip this gate only when the `USER_PROMPT` explicitly says to build without review.
3. Deferral Gate - Every Known Deferrals entry must carry a real ticket id, or the locked review answer must explicitly accept it staying "pending". Otherwise STOP and report which deferrals are unticketed — a TODO comment is not the record, the ticket is.
4. Absorb Context - Read `PLAN_FILE` in full, every file in `DOCS_DIR`, and every back reference (depth 1) so you fully understand prior/related work before writing code. Do NOT read `REVIEW_DIR` — the review page and its images are the human's lane, they carry no mechanism, and images cost ~10x their text in tokens.
5. Execute Phases (builder role) - For each phase in order, top to bottom:
   - Announce the phase you are starting
   - Set the phase and current task marker to `[wip]` in `PLAN_FILE`
   - Implement the task's specific actions. The plan's Invariants are hard constraints and its Scope Fence is a hard boundary: when the code as found conflicts with an invariant, the invariant wins — surface the conflict, do not rationalize the existing behavior. Never cross the fence "helpfully".
   - Run that phase's Testing Strategy commands; loop on failure until they pass
   - Mark each task `[x]` when complete or `[f]` if it cannot be made to pass, then move on
   - Do not start the next phase until the current phase's tasks and tests resolve
6. Independent Test Pass (tester role) - Spawn a tester as a SEPARATE agent (fresh context):
   - Give it ONLY: the plan's Purpose/Problem/Solution, Invariants, Non-Goals & Scope Fence, public interface/API contracts, and the Testing Strategy commands. NEVER the builder's diff, conversation, or implementation rationale — a tester that reads the implementation writes tests that confirm it.
   - Tester discipline: at least one test per Invariant, asserting the contract, not the flow ("the outbound request went to `$server->base_url`", not "returns 200"). Any config/fixture value that must never be used in an outbound call is set to an unmistakable sentinel (e.g. `http://do-not-use:1`) and asserted never hit; never seed two sources of the same value with identical strings — identical seeds make fallback bugs invisible by construction.
   - Mutation check: the tester stashes the core change (`git stash`), confirms its new tests FAIL, then restores (`git stash pop`). A test that passes either way is decoration — rewrite it.
7. Adversarial Review Pass (reviewer role) - Spawn a reviewer as a SEPARATE agent (fresh context): give it the full diff (`git diff <base>`) and the standing checklist below — never the plan rationale or the builder's conversation. It reads the change the way a hostile senior engineer would:
   - Error paths preserve their structured payloads (`retry_after`, error codes) — check every new `catch`
   - A `catch` means what it says — a broad exception class under a narrow label gates on the payload, not the class
   - Secrets never hit logs — verify the mechanism (read the sanitizer), not the intent; key-matching is exact, so enumerate sibling fields
   - Every write that can collide with a unique constraint has a clean 4xx guard path on EVERY route to that write
   - Retry/concurrent repeat is a first-class input — no duplicated rows, slots, sessions, or rate-limit budget
   - A fixed signature with zero callers is unexercised, not covered — grep for production call sites
   - Null does not flow through guards as "clear to proceed"
8. Subagent briefs are ephemeral - Write the tester's and reviewer's briefs into the session scratchpad, never under `PLAN_DIR`. `specs/` holds the plan and the alignment trail; a persisted brief is a stale second copy of the contract.
9. Resolve Findings - Real defects go back to step 5 for the builder to fix (then re-run affected tests). Findings consciously rejected are recorded in `PLAN_FILE`'s Notes with why — one line each, present-tense fact, no dates or actors. No finding disappears silently.
10. Final Validation - Run the global Validation Commands and confirm every box passes, including every Invariant's enforcing check marked `[x]`
11. Report - Summarize what was built per phase, the final status of every task, tester and reviewer findings with their dispositions, and any `[f]` failures that need attention
