# Agent Reference

Checked against https://code.claude.com/docs/en/sub-agents.md on 2026-12-04. Re-check there before relying on a field not listed here.

## Frontmatter Fields

`name` and `description` are required. Multi-word fields are camelCase and must match exactly: Claude Code ignores an unrecognised field without reporting an error, so a typo fails silently.

| Field | Default | Description |
|-------|---------|-------------|
| `name` | — | **Required.** Unique identifier, at most 256 characters, no `:`. The filename does not have to match. |
| `description` | — | **Required.** When Claude should delegate to this agent. |
| `tools` | all tools available to subagents | Tools the agent can use, as a comma-separated string or YAML list. If no entry resolves to a tool, the agent fails to launch. |
| `disallowedTools` | — | Tools to remove. An entry with a specifier, such as `Bash(git push *)`, still removes the whole tool. |
| `model` | the spawning conversation's model | `sonnet`, `opus`, `haiku`, `fable`, a full model ID such as `claude-opus-5-5`, or `inherit`. |
| `effort` | session effort | `low`, `medium`, `high`, `xhigh`, `max`; available levels depend on the model. |
| `permissionMode` | inherits the main conversation's mode | `default` (alias `manual`), `acceptEdits`, `auto`, `dontAsk`, `bypassPermissions`, `plan`. |
| `maxTurns` | — | Maximum agentic turns. At the limit the output is returned marked partial and Claude can resume the agent. |
| `autoCompactWindow` | — | Lower the auto-compact window for this agent to a token count of `100000` or more. |
| `skills` | — | Skills to preload at startup. Full skill content is injected. The agent can still invoke unlisted skills through the Skill tool. |
| `mcpServers` | — | MCP servers added to those the agent inherits. Each entry is a configured server's name or an inline definition. |
| `hooks` | — | Lifecycle hooks scoped to this agent: `PreToolUse`, `PostToolUse`, `Stop` (runs as `SubagentStop`). |
| `memory` | — | Persistent memory scope: `user`, `project`, or `local`. |
| `background` | — | `true` keeps the agent in the background even when Claude asks to wait for it. Custom agents spawned from the main conversation already start in the background. |
| `omitClaudeMd` | `false` | `true` starts the agent without the user, project and local CLAUDE.md files. For agents that take everything from the delegation prompt. |
| `isolation` | — | `worktree` runs the agent in a temporary git worktree. The copy branches from the default branch, not the parent session's `HEAD`. |
| `color` | — | Display colour: `red`, `blue`, `green`, `yellow`, `purple`, `orange`, `pink`, `cyan`. |
| `initialPrompt` | — | Auto-submitted first user turn when the agent runs as the main session agent (`--agent`). |

### Notes

- If both are set, `disallowedTools` is applied first, then `tools` is resolved against what remains. A tool listed in both is removed.
- `permissionMode` is ignored when the main conversation is in `bypassPermissions`, `acceptEdits` or auto mode — the agent runs in that mode instead. `bypassPermissions` takes effect only when the main conversation is already in it.
- `memory` directories: `user` = `~/.claude/agent-memory/<name>/`, `project` = `.claude/agent-memory/<name>/`, `local` = `.claude/agent-memory-local/<name>/`. `project` is the recommended default.
- `memory` adds Read, Write and Edit to the agent's tools, and they work outside the memory directory. A read-only agent with memory therefore can edit project files: say in the body that those tools are for memory only.
- Frontmatter hooks in a project-level agent run only once the workspace folder is trusted
- `skills` is documented with YAML list examples only (`- skill-name`); up to the first 32 names are injected
- `tools: Agent(worker, researcher)` limits which agent types can be spawned only when the agent runs as the main thread (`claude --agent`). In an ordinary subagent definition, `Agent` allows spawning and any type list in the parentheses is ignored; omitting `Agent` prevents spawning.
- "Use proactively" in a description is the documented way to encourage delegation without being asked
- `.claude/agents/` and `~/.claude/agents/` are scanned recursively and identity comes only from `name`, so definitions may sit in subfolders. Keep `name` unique.
- Descriptions of all custom agents load into context; past 15,000 tokens combined, Claude Code warns at startup
- Plugin agents ignore `hooks`, `mcpServers`, `permissionMode` and `initialPrompt`

## Agent Body

The markdown body after frontmatter becomes the agent's **system prompt**. It holds the standing brief — role in a line, then the context, priorities and constraints that apply to every task — not procedural task steps.

What the agent starts with:

- This system prompt plus basic environment details (not the Claude Code system prompt)
- The delegation message Claude writes for the task
- The CLAUDE.md files the main conversation loads, unless `omitClaudeMd` is set
- A git status snapshot
- Any skills named in `skills`

What it does not get: the conversation history, files Claude has already read, skills already invoked, the main conversation's auto memory, and the output style.
