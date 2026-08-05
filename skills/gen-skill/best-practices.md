# Skill Best Practices

## YAML Frontmatter

### Format Rules
- Delimit with `---` on its own line (top and bottom)
- Use spaces, never tabs
- Consistent 2-space indentation for nested values
- String values with special characters must be quoted
- Boolean values are lowercase: `true` / `false`

### Recommended Fields
- `description`: What it does + when to use it (see description rules below)

### Common Optional Fields
- **`name`**: Skill identifier. If omitted, uses directory name
- **`argument-hint`**: Hint for expected input. Use `<required>` and `[optional]` notation
- **`allowed-tools`**: Comma-separated list of tools. Omit to allow all tools
- **`model`**: Model preference (`sonnet`, `opus`, `haiku`). Omit to inherit
- **`effort`**: Effort level override (`low`, `medium`, `high`, `xhigh` (Opus 4.7+), `max`). Omit to inherit from session
- **`context`**: Set to `fork` for isolated subagent execution
- **`agent`**: Subagent type when `context: fork` is set. Built-in: `Explore`, `Plan`, `general-purpose`, or custom agent name. Note: `Plan` is read-only
- **`user-invocable`**: `true` (default) to show in `/` menu. `false` to hide
- **`disable-model-invocation`**: `true` to prevent auto-invocation. Default: `false`
- **`hooks`**: Lifecycle hooks scoped to skill (`PreToolUse`, `PostToolUse`, `Stop`)

See `reference.md` for full field details, types, and defaults.

## Naming Conventions

- Lowercase only
- Hyphens for word separation (no underscores, no spaces)
- Maximum 64 characters
- Descriptive but concise: `test-runner`, `api-docs`, `deploy-staging`
- Avoid generic names: `helper`, `utils`, `tool`
- Avoid redundant suffixes: `skill-skill`, `tool-skill`

## Description Writing

### Format
```
<What it does>. <When to use it / trigger terms>.
```

### Rules
- Description loads into every session's skill listing whether or not the skill is invoked; the body loads only on invocation. So: trigger-matching only — what + when. Execution tactics, constraints, warnings → body.
  - ❌ `...Use when asked to "generate an image". For several images, run one generate per image as run_in_background Bash calls (NOT foreground — the harness serializes those).`
  - ✅ `...Use when asked to "generate an image", "create an image", "edit this image".` — the fan-out tactic lives in the body
- First sentence: what the skill does (action-oriented)
- Second part: when to use it, including natural trigger phrases
- Target 1-3 sentences; 1024 characters is a hard cap, not a budget
- Be specific: "Runs Go unit tests with coverage" not "Tests code"
- Include trigger terms users would say: "Use when user asks to 'run tests', 'check coverage'"
- Do not repeat the skill name in the description

### Trigger Term Patterns
- Use verb phrases: "create X", "generate X", "run X", "deploy X"
- Include variations: "create", "generate", "make", "build" for creation skills
- Include the domain noun: "tests", "docs", "migrations", "deployment"

## Context Efficiency

### Core Principle
SKILL.md is consumed by an AI agent, not read by humans. Every line must earn its place.

### Progressive Loading
- Keep SKILL.md under 500 lines
- Move detailed procedures to supporting files: `workflows/`, `cookbook/`, `prompts/`
- Reference supporting files with: `**Read:** \`path/to/file.md\``
- Agent loads supporting files only when that phase/route is reached

### What to Inline vs Reference
- **Inline**: Purpose, variables, high-level workflow steps, cookbook route headers
- **Reference**: Detailed step-by-step procedures, templates, lengthy examples, extraction logic

### What to Exclude
- Activation/trigger logic (handled by frontmatter `description`)
- Explanatory text for human readers
- Redundant restatements of the description
- Obvious anti-patterns (only include non-obvious, subtle mistakes)

## Content Structure

### Required Section
- **Purpose**: One-liner describing what the skill does. Always present.

### Optional Sections (Weigh Before Including)

- **Variables**: When the skill has configurable options, paths, flags, or settings
  - Internal variables: `SKILL_TOOLS: ${CLAUDE_SKILL_DIR}/tools`
  - User input: `USER_INPUT: $ARGUMENTS` with flags subsection
  - Most skills don't need flags — only add when the skill parses arguments

- **Instructions**: When the skill has rules, constraints, conditions, decision logic
  - Use subsections for grouping related rules
  - Each instruction must be actionable (a rule the agent follows)

- **Tools**: When the skill invokes executable scripts (py/ts/sh/bun)
  - One entry per tool with the call signature (see Tools Format below)

- **Workflow**: When the skill has sequential steps or phases
  - Number the phases
  - Each phase references supporting files if detailed
  - Keep phase descriptions to 2-5 lines in SKILL.md
  - Phases MAY invoke Tools by name

- **Cookbook**: When the skill picks between conditional branches
  - Fixed format per route (see below)
  - Routes are pattern-matched by the agent at runtime
  - Routes MAY invoke Tools by name

- **Report**: When the skill should produce a summary after execution
  - What to show the user when done
  - Keeps output consistent across invocations

### Section Order
```
Purpose > Variables > Instructions > Tools > Workflow > Cookbook > Supporting Files > Report
```

## Subsection Rules

- **`- **Bold Label**:`** for simple groupings
  - 2-4 items with short descriptions
  - No deep nesting needed
  - Example: listing 3 output modes

- **`### Heading`** for substantial content blocks
  - 5+ items or nested content
  - Multi-paragraph explanations
  - Contains its own sub-items

Do not mix both styles within the same parent section.

## Cookbook Format (Fixed)

Every cookbook route follows this exact structure:

```markdown
### Route Name
- **IF:** <condition that triggers this route>
- **THEN:** <what the skill does in this case>
- **EXAMPLES:** <example user phrases that match this route>
```

### Rules
- Route Name should be descriptive: "Docker Environment", "Local Development", "New Project"
- IF condition should be evaluable (file exists, flag set, pattern detected)
- THEN should be actionable (run command, read file, generate output)
- EXAMPLES should be natural phrases a user would say
- THEN MAY reference a Tool by name (e.g. ``run `build` tool with --release``) — never restate the tool's call signature; the Tools section is the single source of truth
- For complex routes, THEN can reference a supporting file: `**Read:** \`cookbook/route-name.md\``

## Tools Format (Fixed)

Every tool entry follows this exact structure:

```markdown
### tool-name
- **Run:** `<exact command with placeholders for args>`
- **Args:** `<arg-name> (<type>, required|optional)`
- **Does:** <one sentence describing what the tool does>
- **Triggers:** "<phrase user would say>", "<another phrase>"
```

### Rules
- Tool name is hyphen-case, descriptive: `create-deposit`, not `tool1`
- `Run:` is the exact shell command an agent should execute (e.g. `uv run tools/create_deposit.py --customer-name "$NAME"`)
- `Args:` repeats per argument; for tools with no args, write `none`
- `Does:` is one short sentence
- `Triggers:` are natural phrases that should map to this tool
- For tools with long signatures or many args, the entry MAY reference a supporting file: `**Read:** \`tools/<name>.md\``
- Each tool's actual implementation lives in `tools/<name>.<py|ts|sh>` — see Supporting Directories

## Skill Focus & Scope

### One Skill = One Capability
- A skill should do one thing well
- If a skill has unrelated branches, split into separate skills
- Skills can invoke other skills for composition

### Scope Indicators
- **Too narrow**: Skill has only one cookbook route with no variables
- **Too broad**: Skill has 10+ cookbook routes spanning different domains
- **Right size**: 2-6 cookbook routes within a single domain, or a focused workflow

### When to Split
- If two routes share no variables, instructions, or workflow steps
- If the description needs "and" to explain unrelated capabilities
- If supporting files serve completely different purposes

## Supporting Directories

Create only when content justifies a separate file:

| Directory | When to Create | Content |
|-----------|---------------|---------|
| `cookbook/` | Cookbook routes need detailed procedures (>10 lines each) | Route procedure files |
| `prompts/` | Skill needs reusable prompt templates | Template files |
| `tools/` | Skill needs executable scripts | TypeScript with Bun (preferred), bash, python scripts |
| `templates/` | Skill generates files from boilerplate | Template files |
| `workflows/` | Multi-phase processes need detailed steps | Phase procedure files |

### Rules
- Do not create empty directories
- Do not create a directory for fewer than 3 files (inline instead)
- Keep references one level deep (no `workflows/sub/deep/file.md`)
- File names should be descriptive: `detect-environment.md`, not `step1.md`

## Config & Gitignore

### Config Files
- Committed config in a skill dir must be `<name>.example`: `.env.example`, `.env.staging.example`, `config.json.example`, `styles.yaml.example`
- Never commit the real file. Every shipped `*.example` implies one ignore line for its real name in `.gitignore`
- Skill body (Instructions or first Workflow phase) must say: if the real file is missing, copy from `.example` and ask the user to fill it — first run on a fresh clone/sync self-heals

### .gitignore Generation
- Generate `.claude/skills/<name>/.gitignore` ONLY when the skill has `tools/` or config files. Prose-only skills: none.
- Per-skill, not a parent-level entry — it travels with the skill on distribution/sync
- Assemble by artifact class present — do not paste one boilerplate block:

| Class | When | Lines |
|---|---|---|
| Runtime artifacts | skill has `tools/` | `logs/`, `*.log`, `state/` |
| Real config | skill ships `*.example` | real name per example (`.env`, `.env.*`, `config.json`), then `!*.example` LAST |
| Deps/build (bun/ts) | ts tools | `node_modules/`, `dist/` |
| Deps/build (python) | py tools | `__pycache__/`, `.venv/` |

- `!*.example` must come AFTER the config ignores — `.env.*` swallows `.env.staging.example` without it; one trailing negation un-ignores every example variant
- Commit `package.json` + `bun.lock` in `tools/` (reproducible deps) — do not ignore them

## Anti-patterns (Non-obvious Only)

- **Embedding full procedures in SKILL.md**: Leads to context bloat. Reference supporting files instead.
- **Generic cookbook conditions**: `IF: user wants X` is untestable. Use observable conditions: `IF: Dockerfile exists`.
- **Mixing agent instructions with human docs**: Agent needs rules and procedures, not explanations of why.
- **Over-specifying allowed-tools**: Restricting tools too tightly causes skill failures. Only restrict when security matters.
- **Putting trigger terms in the body**: The `description` field handles activation. Body instructions are for execution.
- **Putting execution tactics in the description**: The description costs every session's context; the body costs nothing until invoked. By the time a tactic is needed, the body is loaded.
- **Creating skills that duplicate built-in commands**: Check if Claude Code already handles it natively.
- **Using `agent: Plan` when skill writes files**: Plan agent is read-only. Use `general-purpose` or omit.
- **Re-declaring tool invocations in Cookbook or Workflow bodies**: A tool's call signature lives in the Tools section, once. Routes and phases reference tools by name only — they do not restate the command, args, or arg parsing.
- **Putting executable-script logic in a Cookbook procedure file**: If the work is `tools/foo.py`, write the script. Do not write a `cookbook/foo.md` that tells the agent to run inline Python via `python -c`.
- **Writing argument-parsing instructions for skill input**: Skills are read by an LLM, not exec'd by a shell. `$ARGUMENTS` is a freeform sentence the agent interprets, not `argv`. The Tools section's `Args` field plus each tool's `Triggers` already tell the agent what to extract; an Argument Parsing / Input Resolution section restates default LLM behavior and adds noise. Only write parsing rules when the extraction is genuinely non-obvious (e.g. "treat any 36-char hex as `txn_no`, not `merchant_txn_no`").
