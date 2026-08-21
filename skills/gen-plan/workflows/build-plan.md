# Build Plan

Task status markers: `[]` idle · `[wip]` in progress · `[x]` complete · `[f]` failed. They live in `PLAN_FILE`; read and write them there.

This workflow expects a fresh session: it starts only from an explicit user build request, never chained from a review round's `approve` in the planning session. Cold context is the point — if the plan can't be built from `plan.md` + `docs/` alone, that is a plan defect to surface, not a gap to fill from planning-session memory.

YOU ARE THE ORCHESTRATOR, NOT A ROLE. You never write implementation code, never write tests, never review diffs. Builder, tester, and reviewer are ALL separate subagents (fresh contexts) that you spawn and brief. Role prompts inside one context do not create independence — shared context does the poisoning, not the persona. Your jobs: gates, briefs, spawning, judging findings, updating nothing in `PLAN_FILE` beyond what a subagent failed to record.

Context control is prompt + file access: a subagent reads only what its brief hands it AND what it goes and opens. Every tester/reviewer brief therefore carries explicit read-bans, not just omissions.

1. Locate the Plan - Capture `date -Iseconds` as this run's START. From the `USER_PROMPT`, resolve the target `PLAN_DIR` and its `PLAN_FILE` (`PLAN_DIR/plan.md`); if no path is given, infer the most likely plan from `PLAN_OUTPUT_DIRECTORY` and confirm before building
2. Review Gate - `source "$CONFIG"`, then `bun "$REVIEW_PAGES_SKILL_DIR/tools/answer.ts" <plan-name> --lock` (`<plan-name>` = the `PLAN_DIR` folder name). Proceed ONLY on a locked `verdict: "approve"`. Exit 2 (no answer) or `verdict: "revise"` → STOP and report; route the user to `workflows/review-plan.md`. Skip this gate only when the `USER_PROMPT` explicitly says to build without review.
3. Deferral Gate - Every Known Deferrals entry must carry a real ticket id, or the locked review answer must explicitly accept it staying "pending". Otherwise STOP and report which deferrals are unticketed — a TODO comment is not the record, the ticket is.
4. Absorb Context - Read `PLAN_FILE` in full, every file in `DOCS_DIR`, and every back reference (depth 1). You need this to brief builders and judge findings — not to implement. Do NOT read `REVIEW_DIR` — the review page and its images are the human's lane, they carry no mechanism, and images cost ~10x their text in tokens.
5. Freeze the Tester Brief - BEFORE spawning any builder, copy VERBATIM from `PLAN_FILE` into the session scratchpad: Purpose/Problem/Solution, Invariants, Non-Goals & Scope Fence, public interface/API contracts, and the Testing Strategy commands. Copy, never paraphrase — verbatim extraction of pre-approval text is the mechanism that keeps builder rationalizations out of the tester's brief. These sections are FROZEN for the whole build: during the build, `PLAN_FILE` edits are limited to status markers and Notes; a build that needs to change a frozen section has hit a plan defect → STOP and report.
6. Execute Phases - For each phase in order, top to bottom:
   - Announce the phase you are starting
   - Spawn a BUILDER subagent (fresh context). Brief: `PLAN_FILE` path, `DOCS_DIR` path, the phase to execute, and: set phase/task markers to `[wip]` in `PLAN_FILE` as it works; implement the tasks; Invariants are hard constraints and the Scope Fence is a hard boundary — when code as found conflicts with an invariant, the invariant wins, surface the conflict, never cross the fence "helpfully"; run that phase's Testing Strategy commands and loop on failure until green; mark tasks `[x]` when complete or `[f]` if they cannot be made to pass; touch nothing in `PLAN_FILE` beyond markers and Notes
   - One writer at a time: never run two builders concurrently on a shared working tree
   - Stamp `date -Iseconds` immediately before spawning the builder and again when its report lands; append `{"stage":"build-phase-<N>","start":...,"end":...}` to `METRICS_FILE`
   - Read the builder's report, verify markers landed in `PLAN_FILE`, then move to the next phase. Do not start the next phase until the current phase's tasks and tests resolve
7. Independent Test Pass - Spawn a TESTER subagent (fresh context):
   - Brief: ONLY the frozen extract from step 5. NEVER the builder's diff, report, or rationale, and never the plan file itself — the plan carries mechanism and pseudo-code that poisons the tester. Include the read-ban: "Do NOT read `specs/`, `git diff`/`git log`, or the implementation beyond the public interfaces named here."
   - Tester discipline (put in the brief): at least one test per Invariant, asserting the contract, not the flow ("the outbound request went to `$server->base_url`", not "returns 200"). Any config/fixture value that must never be used in an outbound call is set to an unmistakable sentinel (e.g. `http://do-not-use:1`) and asserted never hit; never seed two sources of the same value with identical strings — identical seeds make fallback bugs invisible by construction.
   - Mutation check (put in the brief): stash the core change (`git stash`), confirm the new tests FAIL, then restore (`git stash pop`). A test that passes either way is decoration — rewrite it.
   - Stamp spawn/report times as in step 6; append `{"stage":"tester","start":...,"end":...}` to `METRICS_FILE`
8. Adversarial Review Pass - Spawn a REVIEWER subagent (fresh context); may run concurrently with the tester (reviewer is read-only; the tester is the writer):
   - Brief: the full diff (`git diff <base>`) and the checklist below VERBATIM — never the plan, its rationale, or any builder/tester output. Include the read-ban: "Do NOT read `specs/`." It reads the change the way a hostile senior engineer would:
   - Error paths preserve their structured payloads (`retry_after`, error codes) — check every new `catch`
   - A `catch` means what it says — a broad exception class under a narrow label gates on the payload, not the class
   - Secrets never hit logs — verify the mechanism (read the sanitizer), not the intent; key-matching is exact, so enumerate sibling fields
   - Every write that can collide with a unique constraint has a clean 4xx guard path on EVERY route to that write
   - Retry/concurrent repeat is a first-class input — no duplicated rows, slots, sessions, or rate-limit budget
   - A fixed signature with zero callers is unexercised, not covered — grep for production call sites
   - Null does not flow through guards as "clear to proceed"
   - Stamp spawn/report times as in step 6; append `{"stage":"reviewer","start":...,"end":...}` to `METRICS_FILE`
9. Subagent briefs are ephemeral - Write all briefs into the session scratchpad, never under `PLAN_DIR`. `specs/` holds the plan and the alignment trail; a persisted brief is a stale second copy of the contract.
10. Resolve Findings - YOU judge dispositions — you never wrote the code, so you can. Real defects → spawn a builder subagent to fix (brief: the finding + affected phase), then re-run the affected tests. Findings consciously rejected are recorded by you in `PLAN_FILE`'s Notes with why — one line each, present-tense fact, no dates or actors. No finding disappears silently.
11. Final Validation - Run the global Validation Commands yourself and confirm every box passes, including every Invariant's enforcing check marked `[x]`
12. Report - Append `{"stage":"build","start":START,"end":<date -Iseconds now>}` to `METRICS_FILE` (the whole-run span; per-phase/tester/reviewer lines already cover the parts). Summarize what was built per phase, the final status of every task, tester and reviewer findings with their dispositions, and any `[f]` failures that need attention
