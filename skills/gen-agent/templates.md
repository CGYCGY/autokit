# Agent Structure Templates

Placeholders mark the kind of content that belongs in each spot. Fill them with specifics from the user's idea and project; a line that would read the same for any project is a line to cut.

## Minimal Agent

```markdown
---
name: agent-name
description: Does X. Use when <the situation that calls for it>.
---

You <role in one line> for this project.

<What good work looks like here: what matters most, what is out of scope.>

## Output Contract

### On Success
<What the caller will act on: verdict or result, with file paths.>

### On Failure
<What could not be done and why, plus anything partial that is still useful.>
```

## Standard Agent (With Tools and Instructions)

```markdown
---
name: agent-name
description: Does X with Y expertise. Use when <situation>.
tools: Read, Grep, Glob, Bash
model: sonnet
---

You <role in one line> for this project.

<A short paragraph: the priorities in this domain and their order when they conflict.>

## Instructions

- <Project fact the agent could not infer: layout, convention, command>
- <Constraint> — <the reason it exists>
- <Scope limit: what to leave alone and hand back instead>

## Output Contract

### On Success
<Findings or results in the order the caller should act on them, with file paths.>

### On Failure
<What could not be analysed and why. Include partial findings.>
```

## Full Agent (With Memory and Hooks)

```markdown
---
name: agent-name
description: Does X, Y, Z. Use when <situation>.
tools: Read, Write, Edit, Bash, Grep, Glob
model: opus
memory: project
permissionMode: acceptEdits
hooks:
  PostToolUse:
    - matcher: "Edit|Write"
      hooks:
        - type: command
          command: "./scripts/validate.sh"
---

You <role in one line> for this project.

<What good work looks like here, and what the agent is trusted to change on its own.>

## Instructions

### Project Context
- <Where things live, how they are built and tested>
- <Conventions that differ from the common default>

### Constraints
- <Constraint> — <reason>
- <Constraint> — <reason>

### Memory
- <What is worth recording across sessions, and what is not>

## Output Contract

### On Success
- What changed and why, with file paths
- How it was verified (the command run and its result)
- Anything left for the caller to decide

### On Failure
- What failed and why
- Partial changes made, if any, and the state they leave the repo in
- The next step that would unblock it
```
