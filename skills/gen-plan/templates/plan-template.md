<!-- Fill every {{TOKEN}}, duplicate each block fenced by `repeat` marker comments, then
     delete the markers. Keep a section's contract comment only if it still helps the next agent.
     This file is read by agents only: state present-tense fact, never history. No dates,
     no "changed X to Y", no actor/session lists — the alignment trail lives in
     review/rounds/, the change history lives in git. Rationale that constrains future
     work IS fact and stays ("single-shot because re-auth is near-instant").
     Never reference images here; if the plan needs structure, use a mermaid block or a
     table. Images are human-only and live in review/images/. -->

---
plan: {{PLAN_NAME}}
source: {{SOURCE_TICKET_OR_REQUIREMENT: ticket id, issue URL, or the requirement doc path}}
back_refs:
  <!-- repeat -->
  - {{BACK_REF: path or id of a spec this plan depends on or extends}}
---

# {{PLAN_TITLE}}

## Purpose

{{PURPOSE: what this plan is for, in one short paragraph}}

## Problem

{{PROBLEM: the current behavior and why it is not good enough}}

## Solution

{{SOLUTION: the approach, at the level of contracts and responsibilities}}

<!-- A mermaid block or table here earns its place when the shape of the solution is hard
     to hold in prose (flows, states, ownership). Delete if prose already carries it. -->

```mermaid
{{SOLUTION_DIAGRAM: flowchart/sequence/state diagram of the solution — delete the block if unused}}
```

## Invariants

<!-- UNCONDITIONAL — never dropped; an empty list is a claim the panel gets to challenge.
     Statements that must never be violated, the yardstick downstream agents judge against
     instead of rationalizing from the code as found. Every invariant names the check that
     enforces it, and that same check MUST reappear verbatim in a phase Testing Strategy or
     in Validation Commands. An invariant with no enforcing check is a plan defect. -->

<!-- repeat -->
- [] {{INVARIANT: an "always holds" / "never true" sentence}} — enforced by: `{{ENFORCING_CHECK: the exact test or command that proves it}}`

## Non-Goals & Scope Fence

<!-- UNCONDITIONAL. The boundary the build must not cross. Out-of-scope items are
     decisions, not omissions — a builder that "helpfully" crosses the fence is off-plan. -->

- **branch**: `{{TARGET_BRANCH}}`
- **surfaces touched**: {{TOUCHED_SURFACES: repos, services, packages this plan may edit}}

<!-- repeat -->
- **out of scope**: {{NON_GOAL: what this plan deliberately does not do, and where it lives instead if anywhere}}

## Known Deferrals

<!-- UNCONDITIONAL. Consciously-accepted gaps — decisions awaiting sign-off, not doubts
     (doubts are Open Questions). Approving the plan approves this list. A TODO in code is
     never the record; the ticket is. Build refuses to start while a deferral is "pending"
     unless a review answer accepted it explicitly. -->

<!-- repeat -->
### {{DEFERRAL_TITLE}}

{{DEFERRAL_BODY: what the gap is, why it is acceptable now, what keeps it safe}}

- **ticket**: {{TICKET_ID_OR_PENDING: real ticket id, or `pending`}}

## Open Questions

<!-- UNCONDITIONAL. Real unresolved doubts only — the planner's own, plus surviving
     perspective-panel challenges, which carry a `[lens:<name>]` tag. Each one projects to a
     decision card on the review page, so each needs its options, a one-line consequence per
     option, and a recommendation. Answered questions leave this section entirely: they
     become fact in the sections above. An empty section signals confidence. -->

<!-- repeat -->
### {{QUESTION_ID: kebab-case, unique in this plan}} — {{QUESTION_TITLE}}

{{QUESTION_CONTEXT: one or two lines on what hangs on this}} {{LENS_TAG: `[lens:security]` etc., only when panel-raised — else delete}}

| option | consequence |
| --- | --- |
<!-- repeat -->
| `{{OPTION_VALUE: kebab-case}}` — {{OPTION_LABEL}} | {{OPTION_CONSEQUENCE: one line, what it costs or buys}} |

- **recommended**: `{{RECOMMENDED_OPTION_VALUE}}` — {{WHY_RECOMMENDED}}

## Implementation Phases

**IMPORTANT:** Execute every phase and task step by step, in order, top to bottom.

Status markers: `[]` idle · `[wip]` in progress · `[x]` complete · `[f]` failed. All start
as `[]`; the build workflow moves them as it works.

<!-- repeat: one block per phase -->
### [] Phase {{PHASE_NUMBER}}: {{PHASE_NAME}}

{{PHASE_DESCRIPTION: what exists at the end of this phase that did not before}}

**Files**: {{PHASE_FILES: paths this phase creates or edits, marked new/existing}}

#### {{TASK_NUMBER}}. {{TASK_NAME}}

<!-- repeat -->
- [] {{SPECIFIC_ACTION}}

#### {{LAST_TASK_NUMBER}}. Testing Strategy

{{TESTING_APPROACH: how this phase is proven, including edge cases; name which Invariants
these checks enforce}}

<!-- repeat -->
- [] `{{VALIDATION_COMMAND}}` — {{WHAT_IT_PROVES}}

> Do not exit this phase until every box above is checked. If a command fails, fix the
> cause and re-run — loop until all pass.

## Validation Commands

Run these to prove the whole plan is complete.

<!-- repeat -->
- [] `{{VALIDATION_COMMAND}}` — {{WHAT_IT_PROVES}}

> The plan is not complete until every box is checked and every command passes. If a step is
> genuinely impossible, mark it `[f]` and move on.

## Notes

<!-- Present-tense facts that help build or extend this plan: constraints, dependencies,
     rejected approaches and why they stay rejected, risks, references. Not a log — no dates,
     no actors, no "was X, now Y".
     MUST include one line per perspective-panel challenge that was rejected or already
     addressed, so no challenge disappears silently:
       - {{CHALLENGE}} → {{DISPOSITION: rejected | already addressed}} → {{WHY}}
     Tables and mermaid blocks are welcome; images are not. -->

{{NOTES}}
