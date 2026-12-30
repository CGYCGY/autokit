---
name: gen-agent
description: Creates, updates, or audits Claude Code subagent definitions (`.claude/agents/*.md`). Use when the user wants a new custom agent, a change to an existing one, or a check on why one is not loading, delegating or getting its tools.
argument-hint: <agent idea | change to an agent | "audit" [path]>
allowed-tools: Read, Write, Edit, Glob, Grep, Bash
---

# gen-agent

An agent definition is a system prompt plus limits. It earns a file when the same kind of worker is spawned repeatedly, or when it needs something an ad-hoc delegation cannot have: a restricted tool set, its own model or effort, hooks, memory, or a fixed brief the caller must not rewrite.

## Should this be an agent

- **Nothing**: a one-off task, or a generic reviewer, debugger or explorer. Claude can already delegate those to `general-purpose` or `Explore` with a good prompt.
- **A skill** (gen-skill): the steps of one task, or work that needs the conversation or has to ask the user questions. A subagent sees no history and has no `AskUserQuestion`.
- **An agent**: a standing role whose verbose work should stay out of the main context, or whose limits must be enforced.

## Writing the body

The body holds what is true for every task the agent is handed; the task itself arrives in the delegation message. It starts cold, with this prompt, that message, the CLAUDE.md files and a git status snapshot. Close that gap and stop:

- One line of role. A persona is not context.
- What matters most in this domain and project, in order, for when priorities conflict.
- Project facts it cannot infer and CLAUDE.md does not already say.
- Constraints, each with its reason on the same line, so it can judge the case the rule did not foresee. If neither the user nor the repo gives a reason, ask; do not invent one.
- What to leave alone and hand back. With no edit tools, that includes describing the fix precisely enough for the caller to apply.
- **What the final message contains.** The caller sees only that message, so name what it will act on (verdict, paths, what changed, how it was verified) and what to report when the work is blocked or partial.

Deletion test on every line: without it, would the agent get something wrong? Generic virtues and checklists of what any competent practitioner does fail it. A fixed sequence belongs in the body only when every task follows it and order matters. Plain statements at normal volume: capitals and "CRITICAL" make current models over-apply a rule.

**Description** loads into every session, so keep it to what the agent does and the situation that calls for it ("Use after a migration is written, before it is committed"). Add "use proactively" only when the user wants unprompted delegation: it raises how often Claude delegates, and each delegation starts cold.

**Limits.** Set only the fields the role needs:

- `tools`: a reviewer without Edit and Write can still change files through Bash. Say which matters, and drop Bash or add a hook if read-only must hold.
- `model`: what the user or their CLAUDE.md names for subagents; otherwise omit it, since a pin outlives the model it was chosen for.
- `memory`, `hooks`, `permissionMode`: only for a stated need. Each has a catch listed in `reference.md`.

Read `reference.md` before writing frontmatter. A misspelled field is ignored silently, and several fields do less than their names suggest.

Save to `.claude/agents/<name>.md`, or `~/.claude/agents/` for an agent wanted in every project. Knowledge that several agents share, or that is too long for a system prompt, goes in a skill preloaded with `skills:`.

Requirements the user stated earlier in the conversation (rejected approaches, tool limits, output preferences) are requirements of the agent. If the role or the moment to delegate is still unclear, ask before writing.

## Updating or auditing

For an update, make the requested change, adjust `description` and `tools` if the scope moved, and leave the rest alone. For an audit, apply the tests above and give keep / shrink / retire with the reason; delete nothing without the user's say.

## Before finishing

- Every field appears in `reference.md`; every tool name is real and available to a subagent; hook scripts exist and are executable
- `claude plugin validate <agents-dir>` parses the frontmatter (it does not flag a missing `name`)
- `name` is unique, and no other agent's description claims the same situation
- Give the user one delegation to try: "Use the `<name>` agent to …"
