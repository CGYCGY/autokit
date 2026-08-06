# Build Plan

Task status markers: `[]` idle · `[wip]` in progress · `[x]` complete · `[f]` failed.

Role separation is mandatory: the context that implements never authors its own verification. Independence comes from separate agent contexts — a builder that also writes the tests inherits its own rationalizations and produces tests that confirm the code instead of challenging the contract. Role-playing both in one context does not count.

1. Locate the Plan - From the `USER_PROMPT`, resolve the path to the target plan `.html` file; if no path is given, infer the most likely plan from `PLAN_OUTPUT_DIRECTORY` and confirm before building
2. Review Gate - `source "$SKILL_DIR/.env"`, then `bun "$REVIEW_PAGES_SKILL_DIR/tools/answer.ts" <plan-filename-without-.html> --lock`. Proceed ONLY on a locked `verdict: "approve"`. Exit 2 (no answer) or `needs-work` → STOP and report; route the user to `workflows/review-plan.md`. Skip this gate only when the `USER_PROMPT` explicitly says to build without review.
3. Deferral Gate - Every Known Deferrals entry must carry a real ticket id, or the locked review answer must explicitly accept it staying "pending". Otherwise STOP and report which deferrals are unticketed — a TODO comment is not the record, the ticket is.
4. Absorb Context - Read the full plan: all embedded images, the metadata header, and every back reference (depth 1) so you fully understand prior/related work before writing code
5. Execute Phases (builder role) - For each phase in order, top to bottom:
   - Announce the phase you are starting
   - Set the phase and current task marker to `[wip]` in the plan file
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
8. Resolve Findings - Real defects go back to step 5 for the builder to fix (then re-run affected tests). Findings consciously rejected are recorded in the plan's Notes decision log with why — no finding disappears silently.
9. Final Validation - Run the global Validation Commands and confirm every box passes, including every Invariant's enforcing check marked `[x]`
10. Update Metadata - Append the current ISO timestamp to `modified`, append agent name / session id, and append the relevant commit SHA(s) to the metadata header
11. Report - Summarize what was built per phase, the final status of every task, tester and reviewer findings with their dispositions, and any `[f]` failures that need attention
