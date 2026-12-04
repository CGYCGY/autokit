# Agent Best Practices

## YAML Frontmatter

### Format Rules
- Delimit with `---` on its own line (top and bottom)
- Use spaces, never tabs
- Consistent 2-space indentation for nested values
- String values with special characters must be quoted
- Boolean values are lowercase: `true` / `false`

### Required Fields
- `name`: Agent identifier. Lowercase, hyphens only
- `description`: When Claude should delegate to this agent

### Common Optional Fields
- **`tools`**: Comma-separated list of allowed tools. Omit to inherit all
- **`disallowedTools`**: Comma-separated list of denied tools
- **`model`**: Model preference (`sonnet`, `opus`, `haiku`, `fable`, or full ID). Omit to inherit
- **`effort`**: Effort level override (`low`, `medium`, `high`, `xhigh`, `max`). Omit to inherit
- **`permissionMode`**: Permission handling mode. Omit to inherit the main conversation's mode
- **`maxTurns`**: Maximum agentic turns. Omit for unlimited
- **`skills`**: Skills to preload into agent context
- **`mcpServers`**: MCP servers scoped to this agent
- **`memory`**: Persistent memory scope (`user`, `project`, `local`)
- **`hooks`**: Lifecycle hooks (`PreToolUse`, `PostToolUse`, `Stop`)
- **`background`**: `true` to always run in background
- **`isolation`**: `worktree` for isolated git worktree execution

See `reference.md` for full field details, types, and defaults.

## Naming Conventions

- Lowercase only
- Hyphens for word separation (no underscores, no spaces)
- Descriptive but concise: `code-reviewer`, `db-reader`, `api-tester`
- Avoid generic names: `helper`, `agent`, `worker`
- Avoid redundant suffixes: `reviewer-agent`, `tester-agent`

## Description Writing

### Format
```
<What the agent does>. <When to delegate to it>.
```

### Rules
- First sentence: what the agent does (role-oriented)
- Second part: when Claude should delegate to it
- Maximum 1024 characters
- Be specific: "Reviews migrations for reversibility and lock safety" not "Reviews code"
- Describe the situation that calls for the agent: "Use after a migration is written, before it is committed"
- "Use proactively" only when the user wants the agent to run unasked — it is the documented way to raise how often Claude delegates, and every delegation re-reads its context from cold
- Do not repeat the agent name in the description

## System Prompt Style

### Core Principle
The agent body is a system prompt — the standing brief for every task the agent is handed. A subagent starts cold: it gets this prompt, the delegation message, the project's CLAUDE.md files and a git status snapshot, and nothing of the conversation that led to it. The body's job is to close that gap.

### Writing Style
- One line of role to set focus ("You review database migrations for this project"). A persona does not replace context, so stop at one line.
- Then prose about the work: what matters, what the project does differently, what to leave alone
- The agent receives a different task each time, so write what holds across tasks
- Plain statements at normal volume. Capitals, "CRITICAL" and stacked "always/never" lines make current models over-apply a rule.

### What to Include
- What good work looks like in this domain and project, and the order of priorities when they conflict
- Project facts the agent cannot infer and CLAUDE.md does not already cover: layout, conventions, commands, known traps
- Constraints with their reason on the same line — the reason is what lets the agent judge a case the rule did not foresee
- Scope: what it should not touch or decide, and what to hand back instead
- What to send back (Output Contract)

### What to Exclude
- Sequential task steps (that is a skill pattern)
- Generic virtues: "be thorough", "provide actionable feedback", "ensure high quality"
- Checklists of what any competent practitioner does unprompted (a reviewer checks naming and error handling without being told)
- Activation/trigger logic (handled by `description`)
- Human-facing documentation and restatements of the description

## Content Structure

### Required Sections
- **System Prompt Body**: Role definition and behavioral guidelines (the markdown body itself)
- **Output Contract**: Defines success and failure response format. Always include.

### Optional Sections (Weigh Before Including)

- **Instructions**: When agent has priorities, project facts or constraints it would not infer
  - Use subsections for grouping related rules
  - Each constraint states its reason; drop any line the agent would follow anyway

- **Workflow**: Rare — only when agent always follows a fixed process regardless of task
  - Example: a deployment agent that always validates → builds → deploys → verifies
  - Most agents should NOT have this section

### Section Order
```
System Prompt Body > Instructions > Workflow > Output Contract
```

## Output Contract

### Rules
- Always present in generated agents — the caller sees only the agent's final message, not its work
- Defines what the agent returns on success and on failure
- Ask for what the caller will act on (verdict, file paths, what was changed, what was left) rather than a narration of the process
- Format is flexible — JSON, plain text, structured markdown, whatever fits
- Must have `### On Success` and `### On Failure` subsections
- On Failure should include what went wrong and any partial results

### Format
```markdown
## Output Contract

### On Success
<description of what the agent returns when task completes successfully>

### On Failure
<description of what the agent returns when task fails or partially completes>
```

## Subsection Rules

- **`- **Bold Label**:`** for simple groupings (2-4 items, short descriptions)
- **`### Heading`** for substantial content blocks (5+ items, nested content)
- Do not mix both styles within the same parent section

## Agent Focus & Scope

### One Agent = One Role
- An agent should specialize in one domain
- If an agent covers unrelated domains, split into separate agents
- Agents can be chained from the main conversation for multi-step workflows

### Scope Indicators
- **Too narrow**: Agent only handles one specific file or pattern
- **Too broad**: Agent covers testing, deployment, and documentation
- **Right size**: Focused on one domain (code review, debugging, data analysis)

## Supporting Directories

Create only when content justifies a separate file:

| Directory | When to Create | Content |
|-----------|---------------|---------|
| `prompts/` | Agent needs reusable prompt templates | Template files |
| `reference/` | Agent needs detailed domain reference material | Reference docs |
| `scripts/` | Agent needs executable helper scripts | Bash/Python scripts |

### Rules
- Do not create empty directories
- A lone reference file sits directly in `.claude/agents/<agent-name>/` instead of in a subdirectory of its own
- Keep references one level deep
- File names should be descriptive

## Anti-patterns (Non-obvious Only)

- **Writing task steps in agent body**: Agent body is a system prompt, not a procedure. The task comes from delegation.
- **Persona instead of context**: "You are a senior expert in X" followed by generic advice gives the agent nothing it lacked. The project's priorities and conventions do.
- **Stripping the reason off a constraint**: A bare "never edit generated files" is applied literally; with "— they are overwritten on build" the agent knows what counts as generated.
- **Omitting Output Contract**: Every agent must define success/failure responses so the caller knows what to expect.
- **Over-restricting tools**: Only restrict when security matters. Too-tight restrictions cause agent failures.
- **Using `permissionMode: bypassPermissions` casually**: Only for trusted, well-tested agents.
- **Preloading too many skills**: Each preloaded skill adds to context. Only preload what the agent always needs.
- **Setting `memory` without purpose**: Only enable memory when the agent benefits from cross-session learning.
