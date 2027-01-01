---
name: go
description: End discussion and carry out the agreed work to a final report while the user is away.
argument-hint: "[<workflow>] [instructions]"
disable-model-invocation: true
---

```
route:
  (none)   orchestrate from this thread
  <name>   this skill's workflows/<name>.md replaces Defaults; missing: stop
```

Carry out what we agreed; rejected options stay out.

## Defaults

- I am away until your final report: never stop to ask or wait for approval; make every decision yourself and keep going until all of it is done
- Subagents build, test and fix, in parallel; config and tiny changes yourself
- Subagent models: Opus (medium), Sonnet (high), Astra (high)
- Review by another provider than the builder; risky changes by two providers
- Other orchestrator threads only when needed (another repo, a workstream too big for here); brief, follow, check them
- Threads you open: one group with this one, created if missing
- No force-push, no rewriting published history
- "Done" from a subagent is a claim: see the proof on the integrated result before you report it
- Final report: changed, passed, unverified, decisions, needs me

This skill's `workflows/default.md`, if present, adds to Defaults and wins where they differ.
