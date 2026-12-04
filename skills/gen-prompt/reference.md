# Prompt Reference

## Prompt Standard Sections

Generated prompts follow this structure. Include only what's needed.

| Section | When to Include | Required? |
|---------|----------------|-----------|
| **Purpose** | Always | Yes |
| **Variables** | When prompt needs user input or configurable values | No |
| **Instructions** | When prompt has context, constraints or priorities the agent would not infer | No |
| **Workflow** | When order matters (steps that fail or do damage out of sequence) | No |
| **Output Contract** | When the result has a required shape or partial results need handling | No |

### Purpose
One-liner describing what the prompt does. Present in every generated prompt.

### Variables
User inputs the prompt accepts. Use `$ARGUMENTS` for all arguments or `$ARGUMENTS[N]`/`$N` for positional access.

### Instructions
Context, constraints and priorities the agent would not infer. Each constraint states its reason.

### Workflow
Order-dependent steps. Number them. For judgment work, describe the result and its check in Instructions instead. If steps need detailed sub-procedures, the idea is better suited as a skill.

### Output Contract
Defines what the prompt produces. Include when the shape matters; `### On Failure` is optional and belongs where a partial result is plausible.

```markdown
## Output Contract

### On Success
<what the prompt produces when task completes>

### On Failure
<what happens when task fails or partially completes>
```

## Frontmatter (Saved Prompts Only)

Saved prompts (`.claude/commands/<name>.md`) can include frontmatter. Display-only prompts do not.

| Field | Required | Description |
|-------|----------|-------------|
| `description` | Recommended | What the prompt does and when to use it. |
| `argument-hint` | No | Hint for expected arguments. e.g. `[project-path]`, `[filename]`. |
| `allowed-tools` | No | Tools pre-approved for the invoking turn (no permission prompt). Does not restrict other tools. |
| `disallowed-tools` | No | Tools removed while the prompt is active. Use this to restrict. |
| `arguments` | No | Named positional arguments for `$name` substitution. |
| `disable-model-invocation` | No | `true` to prevent Claude from auto-invoking. |
| `model` | No | Model to use. Omit to inherit. |
| `effort` | No | Effort level override. Options: `low`, `medium`, `high`, `xhigh`, `max`. |

### Notes

- Saved prompts support the same frontmatter as skills except `name` and `paths`, but most fields are unnecessary for simple prompts
- `description` and `argument-hint` are the most commonly used
- For a read-only prompt, restrict with `disallowed-tools` (e.g. `Write, Edit`); `allowed-tools` only pre-approves

## String Substitutions

Available in prompt content:

| Variable | Description |
|----------|-------------|
| `$ARGUMENTS` | All arguments passed when invoking the prompt. |
| `$ARGUMENTS[N]` | Access a specific argument by 0-based index. |
| `$N` | Shorthand for `$ARGUMENTS[N]`. |
| `$name` | Named argument declared in the `arguments` field. |
| `${CLAUDE_SESSION_ID}` | Current session ID. |
| `${CLAUDE_PROJECT_DIR}` | Project root. |

## Complexity Threshold

If any of these are true, suggest gen-skill instead:

- Needs multiple execution paths (Cookbook)
- Needs supporting files or directories
- Exceeds 500 lines
- Has more than 2 distinct modes of operation
- Needs `context: fork` or agent delegation
