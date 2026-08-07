# Perspective Panel

Subworkflow of Create Plan (and of Review Plan on major revision rounds). The planner's Open Questions can only contain doubts the planner already has — the worst escapes are the things it is confident about. The panel generates doubts from viewpoints the planner does not hold.

## Rules

- Panelists are independent: spawn each lens as a SEPARATE agent via the Agent tool, all in ONE message so they run concurrently. Fresh contexts only — never forks of the planning conversation. Shared context inherits the planner's rationalizations, which is exactly the failure this panel exists to catch; a persona prompt inside the planner's own context does not count as a lens.
- Each panelist receives exactly three things: the original requirement text (the `USER_PROMPT` / ticket, NOT the planner's interpretation of it), the `PLAN_FILE` path (the agent reads `plan.md` itself, and any `DOCS_DIR` file it links), and its lens charter below. Nothing else — no planning conversation, no design rationale, and never the review page (panelists challenge the spec, not the human-facing summary of it).
- The panel is advisory: the planner adjudicates every challenge. But no challenge is dropped silently — rejected and already-addressed ones each get a one-line note in `plan.md`'s Notes (challenge → disposition → why), written as present-tense fact: no date, no actor, no round.

## Lenses

Default: spawn all four. Skip a lens only when it plainly cannot apply to the plan's domain, and say so in the Report.

| Lens | Charter — challenge the draft plan for... |
| --- | --- |
| exploratory-user | What a human clicking the real app does that the plan never mentions: retries the same action, abandons a flow midway then starts over, submits twice, uses two tabs, comes back after expiry. Enumerate concrete scenarios and what state each leaves behind (rows, slots, sessions, budgets). |
| security | Tenant/user isolation on every parameter-bound route, authorization on every mutation (the row, not just the caller), secrets or PII reaching logs, and trust placed in any client-supplied value. |
| operations | How drift and failure are detected after ship: counters vs reality, reconciliation for legacy/pre-existing data, observability of the new paths, rollback story, what a wrong value looks like in production and who notices. |
| adversarial-senior | Error paths that drop structured payloads, broad catches under narrow labels, unique-constraint collisions without a guard path on every route to the write, null flowing through guards as "clear to proceed", and code that is specified but has zero callers. |

## Panelist Prompt Shape

> You are the {lens} reviewer for an implementation plan. Read the plan at {`PLAN_FILE` path} and any doc it links. The original requirement is: {requirement text}. Per your charter — {charter row} — return a list of challenges, each as: title; evidence (file/line, scenario, or plan section); why the plan as written misses or under-specifies it; proposed disposition: `invariant` (a "never true" statement the plan must enforce), `deferral` (a gap to consciously accept and ticket), or `question` (a decision the human reviewer must make). Do not propose implementations. Return an empty list only if you genuinely found nothing after reading the full plan.

## Merge

Every destination below is a section of `PLAN_FILE`.

1. Collect all challenges and dedupe across lenses (same underlying issue → keep the strongest phrasing, note both lenses).
2. Discard challenges the plan already addresses — cite the covering section in the Notes entry.
3. Route each survivor:
   - Clear hard constraint → add to **Invariants**, with an enforcing check named (and added to a Testing Strategy or Validation Commands)
   - Gap the planner consciously accepts → add to **Known Deferrals** with ticket id or "pending"
   - Needs the human's decision → add to **Open Questions**, summary tagged with the lens (e.g. `[lens:security]`). These surface as decision cards on the next review page projection, so phrase each as a decision the human can make without knowing the mechanism.
4. Write the Notes entries for everything not routed in step 3 — one line each, present-tense fact.
5. Report counts to the calling workflow: raised / merged per destination / rejected.
