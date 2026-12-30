# Skill Reference

Checked against https://code.claude.com/docs/en/skills.md on 2026-12-04. Re-check there before relying on a field not listed here.

## Frontmatter Fields

All fields are optional. Only `description` is recommended. A field name must match exactly: Claude Code ignores an unrecognised field without reporting an error, so a typo fails silently. Frontmatter is read only when `---` is the file's first line.

| Field | Default | Description |
|-------|---------|-------------|
| `name` | directory name | Command name shown in the `/` menu. Lowercase, numbers, hyphens. |
| `description` | first non-empty line of content | What the skill does and when to use it. Claude uses this to decide when to apply the skill. Put the key use case first: `description` plus `when_to_use` is truncated at 1,536 characters in the skill listing. |
| `when_to_use` | — | Extra context for when to invoke the skill, such as trigger phrases or example requests. Appended to `description` in the listing and counts toward the same 1,536-character cap. Note the underscores. |
| `argument-hint` | — | Hint shown during autocomplete. e.g. `[issue-number]`, `[filename] [format]`. |
| `arguments` | — | Named positional arguments for `$name` substitution. Space-separated string or YAML list; names map to positions in order. |
| `disable-model-invocation` | `false` | `true` = only the user can invoke it with `/name`. Also stops it being preloaded into subagents. |
| `user-invocable` | `true` | `false` = hidden from the `/` menu and not runnable by typing `/name`; only Claude invokes it. |
| `allowed-tools` | — | Tools Claude may use without a permission prompt during the turn that invokes the skill. A pre-approval, not a restriction: every other tool stays callable under normal permissions. Space- or comma-separated string, or YAML list; accepts rules such as `Bash(git add *)`. |
| `disallowed-tools` | — | Tools removed from Claude's pool while the skill is active. This is the field that restricts. Same formats as `allowed-tools`. |
| `model` | session model | Model for the turn when the skill is run with `/name`. Accepts `/model` values or `inherit`. When Claude invokes the skill itself, the session keeps its model. With `context: fork`, sets the fork's model. |
| `effort` | session effort | Effort for the rest of the current turn: `low`, `medium`, `high`, `xhigh`, `max` (available levels depend on the model). With `context: fork`, sets the fork's effort. |
| `context` | — | Set to `fork` to run the skill as a subagent. See below. |
| `agent` | `general-purpose` | Subagent type when `context: fork` is set. Built-in: `Explore`, `Plan`, `general-purpose`, or a custom agent from `.claude/agents/`. |
| `background` | `true` | Only with `context: fork`. `false` = wait for the fork's result in the invoking turn instead of running it in the background. |
| `hooks` | — | Hooks scoped to the skill, as a YAML map keyed by event name (`PreToolUse`, `PostToolUse`, `Stop`). |
| `paths` | — | Glob patterns for files that activate the skill. Comma-separated string or YAML list, relative to the primary working directory. |
| `shell` | `bash` | Shell for `` !`command` `` injection blocks: `bash` or `powershell`. |
| `metadata` | — | Free-form YAML map for your own tooling. Claude Code does not act on it. |
| `license`, `compatibility` | — | Agent Skills spec fields. Accepted, not acted on. |

### Notes

- Outside Claude Code (claude.ai uploads, the Skills API) only `name`, `description`, `license`, `compatibility`, `metadata` and `allowed-tools` are allowed; any other field is a hard error. A skill meant to be portable stays within those.
- Once a skill loads, its content stays in context for the following turns, so body length is a recurring cost

### `context: fork`

- The fork does not see the conversation history. The skill content is its whole task, so it has to stand on its own.
- It needs an explicit task. A skill that is only guidelines gives the fork nothing to do and it returns without useful output.
- It runs in the background by default, with the narrower tool set of background subagents and outside the session's checkpoints (`/rewind` will not undo its edits). Set `background: false` when the steps need the full tool set or the result is needed in the same turn.
- `agent` only takes effect with `context: fork`. `Plan` and `Explore` are read-only and start without CLAUDE.md, so put everything the task needs in SKILL.md; use `general-purpose` when the skill writes files.

## String Substitutions

Available in skill content (the markdown body, not frontmatter):

| Variable | Description |
|----------|-------------|
| `$ARGUMENTS` | All arguments as typed. If no placeholder appears in the content, arguments are appended as `ARGUMENTS: <value>`. |
| `$ARGUMENTS[N]`, `$N` | One argument by 0-based index (`$0` is the first). Shell-style quoting applies, so `"hello world"` is one argument. |
| `$name` | Named argument declared in the `arguments` field. |
| `${CLAUDE_SESSION_ID}` | Current session ID. Useful for logging or session-specific files. |
| `${CLAUDE_EFFORT}` | Current effort level. |
| `${CLAUDE_SKILL_DIR}` | Directory containing the skill's SKILL.md. Use for bundled scripts and files regardless of working directory. Also substituted in Bash rules in `allowed-tools`. |
| `${CLAUDE_PROJECT_DIR}` | Project root. Also substituted in Bash rules in `allowed-tools`. |
| `${CLAUDE_PLUGIN_ROOT}`, `${CLAUDE_PLUGIN_DATA}` | Plugin install directory and persistent data directory. Plugin skills only. |

- A missing indexed argument (`$2` with one argument passed) stays in the content unchanged; a missing named argument becomes an empty string
- To write a literal `$1` or `$ARGUMENTS` in prose, escape it: `\$1.00`

### `${CLAUDE_SKILL_DIR}` Usage

```markdown
## Variables

SKILL_TOOLS: ${CLAUDE_SKILL_DIR}/tools
SKILL_ASSETS: ${CLAUDE_SKILL_DIR}/assets
```

This works regardless of where the user invokes the skill from.

## Command Files

A `.md` file in `.claude/commands/` (or `~/.claude/commands/`) is the older single-file form and still works. Prefer a skill for new work.

- It accepts the same fields except `name` and `paths`. The filename is the command; a subdirectory becomes a prefix: `frontend/component.md` is `/frontend:component`.
- Claude can invoke it unprompted, like a skill, unless it sets `disable-model-invocation: true`. Without a `description`, its first non-empty line is used as one.
- A skill with the same name wins over the command file.
- If it needs supporting files, move it to `.claude/skills/<name>/SKILL.md`; the typed name stays the same.

## Shell Injection

`` !`command` `` runs before the content reaches Claude and is replaced by its output. For several lines, open a fenced block with ` ```! `.

- Recognised only at the start of a line or after whitespace; `` KEY=!`cmd` `` stays literal
- A non-zero exit aborts the whole invocation; append `|| true` where failure is expected
- It never prompts: outside auto mode, a command not already allowed aborts the invocation, so pre-approve it in `allowed-tools`

## Gotchas

- `allowed-tools` pre-approves; it does not restrict. A checked-in skill grants itself that access on every machine that runs it, so keep bare `Bash` for skills that need it. `disallowed-tools` is the field that restricts.
- `context: fork` starts without the conversation, so it cannot use earlier turns or ask the user a question. Omit it for any skill that might need either.
- `agent: Plan` and `agent: Explore` are read-only. A forked skill that writes files uses `general-purpose`.
- `model:` pins the skill to that model whenever it is run with `/name`. Omit it unless the user names a model; a pin outlives the model it was chosen for.
- `$ARGUMENTS` is a sentence the agent reads, not `argv`. Write parsing rules only where extraction is ambiguous ("a 36-char hex is `txn_no`, not `merchant_txn_no`").
- `disable-model-invocation: true` means only a typed `/name` runs the skill; saying "deploy" in a message no longer does. Use it for side effects the user wants behind an explicit command, and not on a skill built around their spoken shorthand.
- Portable skills (claude.ai uploads, the Skills API) cap `description` at 1024 characters.

## Skill .gitignore

Only for a skill with `tools/` or config files, and placed inside the skill directory so it travels with the skill.

- Runtime: `logs/`, `*.log`, `state/` — never scaffold these directories
- Real config: one line per shipped `*.example` (`.env`, `.env.*`, `config.json`), then `!*.example` last. Order matters: `.env.*` swallows `.env.staging.example` unless the negation comes after it.
- Deps: `node_modules/`, `dist/` for Bun/TS; `__pycache__/`, `.venv/` for Python. Commit `package.json` and `bun.lock` in `tools/`.
- The skill body says: if the real config file is missing, copy it from `.example` and ask the user to fill it in.
