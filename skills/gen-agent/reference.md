# Agent Reference

Checked against https://code.claude.com/docs/en/sub-agents.md on 2026-12-30. Re-check there before relying on a field not listed here.

## Frontmatter Fields

`name` and `description` are required. Multi-word fields are camelCase and must match exactly: Claude Code ignores an unrecognised field without reporting an error (`claude --debug` logs it as `does not recognize or apply`).

| Field | Default | Description |
|-------|---------|-------------|
| `name` | — | **Required.** Unique identifier. At most 256 characters, no `:`, no leading `-`. Convention: lowercase with hyphens, file named after it; the filename does not have to match. |
| `description` | — | **Required.** When Claude should delegate to this agent. |
| `tools` | every tool available to subagents | Allowlist, as a comma-separated string or YAML list. `mcp__<server>__*` grants a whole MCP server. If no entry resolves to a tool, the agent usually fails to launch. |
| `disallowedTools` | — | Tools to remove. Same format; `mcp__<server>` removes a server, `mcp__*` removes all MCP tools. An entry with a specifier, such as `Bash(git push *)`, still removes the whole tool. |
| `model` | see Model and effort | `sonnet`, `opus`, `haiku`, `fable`, a full model ID, or `inherit`. |
| `effort` | see Model and effort | `low`, `medium`, `high`, `xhigh`, `max`; available levels depend on the model. |
| `permissionMode` | main conversation's mode | `default` (alias `manual`), `acceptEdits`, `auto`, `dontAsk`, `bypassPermissions`, `plan`. Often overridden; see Permissions. |
| `maxTurns` | — | Maximum agentic turns. At the limit the output is returned marked partial and Claude can resume the agent. |
| `autoCompactWindow` | — | Lower the auto-compact window to a token count of `100000` or more, as a plain integer. |
| `skills` | — | Skills injected in full at startup, as a YAML list; the first 32 names. The agent can still invoke unlisted skills through the Skill tool. A skill with `disable-model-invocation: true` cannot be preloaded, and a missing one is skipped with only a debug-log warning. |
| `mcpServers` | — | MCP servers added to those the agent inherits. Each entry is a configured server's name or an inline definition (`stdio`, `http`, `sse`, `ws`). An inline server stays out of the main conversation's context. |
| `hooks` | — | Lifecycle hooks active only while this agent runs: commonly `PreToolUse`, `PostToolUse`, `Stop` (runs as `SubagentStop`). |
| `memory` | — | Persistent memory scope: `user`, `project`, or `local`. |
| `background` | — | `true` keeps the agent in the background even when Claude asks to wait for it. Custom agents spawned from the main conversation already start in the background. |
| `omitClaudeMd` | `false` | `true` starts the agent without the user, project and local CLAUDE.md files (managed policy files still load). For agents that take everything from the delegation prompt. |
| `isolation` | — | `worktree` runs the agent in a temporary git worktree, branched from the default branch, not the parent session's `HEAD`: unmerged and uncommitted work is absent. |
| `color` | — | `red`, `blue`, `green`, `yellow`, `purple`, `orange`, `pink`, `cyan`. |
| `initialPrompt` | — | Auto-submitted first user turn when the agent runs as the main session agent (`--agent`). |
| `experimental` | — | Map. `cacheTtl: 5m` or `1h` inside it sets the prompt cache lifetime; at the top level it is ignored. |

Nesting that is easy to get wrong:

```yaml
hooks:
  PreToolUse:
    - matcher: "Bash"
      hooks:
        - type: command
          command: "./scripts/validate.sh"   # JSON on stdin; exit 2 blocks the call
mcpServers:
  - github                                   # already configured
  - playwright:                              # inline
      type: stdio
      command: npx
      args: ["-y", "@playwright/mcp@latest"]
```

## Location and loading

- Precedence when names clash: managed settings, `--agents` JSON, project `.claude/agents/`, `~/.claude/agents/`, plugin. Among nested project directories, the one closest to the working directory wins.
- Both directories are scanned recursively and identity comes only from `name`, so definitions may sit in subfolders. Two files with the same name under one directory: only one loads.
- A file is skipped, with at most a debug-log line, when `---` is not the first line, the YAML does not parse, or `name` or `description` is missing. A `.md` without `name` counts as documentation, so reference files may sit beside agents.
- Edits are picked up within a few seconds. Restart for directories added with `--add-dir`, or if a new agent is not found.
- Past 15,000 tokens of combined custom-agent descriptions, Claude Code warns at startup.
- Plugin agents ignore `hooks`, `mcpServers`, `permissionMode` and `initialPrompt`.

## What the agent starts with

This system prompt plus basic environment details (not the Claude Code system prompt), the delegation message, the CLAUDE.md files, a git status snapshot, and any preloaded `skills`. It does not get the conversation history, files Claude has read, skills already invoked, or the output style. `cd` does not persist between its Bash calls.

## Tools

- `disallowedTools` is applied first, then `tools` is resolved against what remains. A tool in both is removed.
- Never available, even if listed: `AskUserQuestion`, `EnterPlanMode`, `ScheduleWakeup`, `Workflow`, and `ExitPlanMode` unless `permissionMode` is `plan`.
- Background agents, the default, get a smaller set: MCP tools, file, search, shell and web tools, `Skill`, `ToolSearch`, `SendMessage`, `Monitor`, `Artifact` and a few more. Other built-in tools are removed without an error, even when listed.
- `Agent` in `tools` lets the agent spawn its own subagents (three layers deep by default); omitting it from a `tools` list prevents that. `Agent(worker, researcher)` limits the types only when the agent runs as the main thread (`claude --agent`); in a subagent the list in parentheses is ignored.
- To block some commands of a tool, use a `PreToolUse` hook or a `permissions.deny` rule in settings.
- Omitting `Skill` from `tools`, not leaving `skills` empty, is what stops an agent invoking skills.

## Model and effort

- Model, first match wins: the `model` Claude passes on the call, this field, `CLAUDE_CODE_SUBAGENT_MODEL`, the spawning conversation's model. A family alias resolves to the parent's version when the parent is in the same family.
- `effort` overrides the session's level but not `CLAUDE_CODE_EFFORT_LEVEL`. An agent on a different model from the main conversation does not pick up the level chosen with `/effort`, so set the field if the level matters.

## Permissions

- When the main conversation is in `bypassPermissions`, `acceptEdits` or auto mode, the agent runs in that mode and `permissionMode` is ignored. When it is in `plan`, the agent stays in plan mode.
- `bypassPermissions` takes effect only when the main conversation is already in it.
- `dontAsk` denies anything not pre-approved. An agent that needs Bash under it also needs matching `permissions.allow` rules.
- Hooks and inline MCP servers in a project-level agent are skipped until that exact folder is trusted; a trusted parent folder or a `-p` session does not count. The agent still runs, so a hook that enforces a limit is silently absent.
- A hook script that is not executable fails instead of blocking.

## Memory

- `user` = `~/.claude/agent-memory/<name>/`, `project` = `.claude/agent-memory/<name>/` (the recommended default, shareable in git), `local` = `.claude/agent-memory-local/<name>/`.
- The first 200 lines or 25KB of its `MEMORY.md` load at startup, with instructions for maintaining it. Say in the body what is worth recording.
- It adds Read, Write and Edit to the agent's tools, and they work outside the memory directory. A read-only agent with memory can therefore edit project files: state in the body that those tools are for memory only, or list Write and Edit in `disallowedTools`, which also stops it saving memory with them.
- It has no effect when auto memory is turned off.
