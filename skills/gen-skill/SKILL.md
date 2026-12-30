---
name: gen-skill
description: Creates, updates, or audits Claude Code skills and saved slash commands. Use when the user wants a new skill or command, a change to an existing one, or a keep/shrink/retire verdict on skills they already have.
argument-hint: <skill idea | change to a skill | "audit" [path]>
allowed-tools: Read, Write, Edit, Glob, Grep, Bash
---

# gen-skill

A skill is context the agent does not have. It earns its place only where a current model, given the repo and the request, would otherwise get something wrong. Everything else in a skill is yesterday's procedure pinned over today's better default.

## Should this be a skill

Decide before writing, and say which it is:

- **Nothing** — the model already does it well from the request alone: generic code review, "generate a Makefile", summarising a diff. Say so and stop; if one house preference is buried in the idea, offer it as a CLAUDE.md line.
- **A CLAUDE.md line** — a standing preference that applies to all work rather than to one task: a commit format, "no SQLite in tests when prod is Postgres".
- **A skill** — a task that needs what only the author knows: private endpoints, paths and credential flows; bundled scripts; gotchas that each cost a debugging session; decisions already made (the chosen stack, a threshold, a house rule); a domain's local facts.

Facts, tools, gotchas and decisions stay true across model generations. Procedure and general knowledge go stale with each one, so they are what to leave out.

## Writing it

**Deletion test.** For each line: without it, would the agent get something wrong? If not, cut it. What survives is usually names, paths, commands, formats, what done looks like and the check that shows it, constraints, and which way to lean on the hard calls.

**A constraint keeps its reason**, on the same line: "push to a branch — `main` deploys on every commit". The reason is what lets the agent handle the case the rule did not foresee. If the user gave none and the repo does not show one, ask; an invented reason steers the unforeseen case wrongly.

**Term of art over paraphrase.** Write "shift left", not "move testing and security checks earlier in the process"; "idempotent", "fail closed", "strangler fig". The term is shorter and carries more than the paraphrase. This holds for established terms only: project jargon or a label the user coined gets defined once.

**Order as a chain, facts on the steps.** When steps fail or do damage out of sequence, write the sequence as one chain and hang each non-obvious fact on its step. Keep the whole chain: the facts are why it is worth writing, and the order is what they hang on.

```
"deploy" = bump (next patch unless told) → `bunx wxt zip` → ZIP's manifest.json matches version
→ commit, push `main` → tag `v<version>` (never move an existing tag)
→ GitHub Release: user-facing changelog + ZIP → verify asset checksum, share links
```

`"deploy" = …` also binds the user's shorthand to its meaning; do that whenever they have a word for the task. Judgment work (review, analysis, writing, debugging) gets no steps at all: state the outcome, the constraints and the check.

**Shape follows content.** There is no required section set and no minimum length; a ten-line skill is a good skill. Plain statements at normal volume: capitals and "CRITICAL" make current models over-apply a rule.

**Description** is the one part loaded into every session: what it does and when, as the user's intent, in one to three sentences. Quote only wording the intent would not predict (jargon, a product name, their shorthand). Tactics and warnings go in the body.

**Files.** SKILL.md loads in full on every invocation and stays in context for the rest of the session. What only some runs need goes in a sibling file, named at the point it is needed. Scripts go in `tools/`. Committed config is `<name>.example` only.

Say what the skill's result is for and who reads it; that decides its depth and tone better than any format rule.

Requirements the user already stated earlier in the conversation (runtime, paths, things they rejected) are requirements of the skill. If the purpose or the moment it applies is still unclear, ask before writing.

Save to `.claude/skills/<name>/SKILL.md` unless told otherwise. Frontmatter fields, substitutions and their gotchas: `reference.md`.

## Updating a skill

Make the requested change, and apply the deletion test to the section it lands in. Leave the rest alone unless asked for an audit.

## Audit

For "audit", "is this still needed", or a review after a model upgrade. Per skill, sort its content into fact / tool / gotcha / decision versus procedure / general knowledge, then give a verdict:

- **keep** — mostly the first group
- **shrink** — name what survives and roughly how many lines
- **retire** — nothing survives, or what survives is a CLAUDE.md line (quote it)

Also flag: contradictions with CLAUDE.md or another skill, pinned versions and model names that have aged, a `model:` field holding the skill on an older model, and overlap with a built-in command. Where a verdict is a coin flip, run the same task with and without the skill and compare the results. Report a table of skill, what survives, verdict, with the flags listed under it; delete nothing without the user's say.

## Before finishing

- Every frontmatter field name appears in `reference.md` — an unknown field is ignored silently
- Every file of the skill's own that the body names exists; no empty directories
- No other installed skill claims the same trigger words. If one does, narrow this description or tell the user about the clash
- Give the user one real invocation to try
