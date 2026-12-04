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
- **`allowed-tools`**: Tools pre-approved for the invoking turn, so Claude uses them without a permission prompt. Does not restrict — every other tool stays callable. To remove tools, use `disallowed-tools`
- **`when_to_use`**: Extra trigger context (phrases, example requests) appended to `description` in the listing
- **`model`**: Model for the turn when run with `/name` (`sonnet`, `opus`, `haiku`, `fable`, or full ID). Omit to inherit
- **`effort`**: Effort level override (`low`, `medium`, `high`, `xhigh`, `max`). Omit to inherit from session
- **`context`**: Set to `fork` to run as an isolated subagent. The fork starts without the conversation history, so use it only for self-contained work that needs neither earlier turns nor a clarifying question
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
<What it does>. <When to use it, as the user's intent>.
```

### Rules
- Description loads into every session's skill listing whether or not the skill is invoked; the body loads only on invocation. So: trigger-matching only — what + when. Execution tactics, constraints, warnings → body.
  - ❌ `...Use when asked to "generate an image". For several images, run one generate per image as run_in_background Bash calls (NOT foreground — the harness serializes those).`
  - ✅ `...Use when asked to "generate an image", "create an image", "edit this image".` — the fan-out tactic lives in the body
- First sentence: what the skill does (action-oriented)
- Second part: when to use it, stated as the user's intent
- Target 1-3 sentences. 1024 characters is the cap for skills that must also load outside Claude Code; inside it, `description` plus `when_to_use` is truncated at 1,536 in the listing. Neither is a budget.
- Be specific: "Runs Go unit tests with coverage" not "Tests code"
- Do not repeat the skill name in the description

### Stating When It Applies
- Name the intent and the domain noun: "Use when the user wants tests run or coverage checked"
- Quoted trigger phrases are supported and fine in moderation: a few the user really says, in `description` or in `when_to_use`
- Do not pad with synonyms ("create", "generate", "make", "build"). Claude matches on meaning, and every phrase is loaded into every session.
- Always quote wording the intent would not predict: project jargon, a product name, a shorthand the user types
- If a skill is being missed in practice, widen the intent it names, then add the phrase that was missed

## Writing for the Agent

### Core Principle
The reader is a capable agent that starts with none of the author's context. A line earns its place by telling it something it could not work out alone.

### What to Include
- Project facts: paths, commands, environments, naming conventions
- What done looks like, and the check that shows it (a command, an observable state)
- Constraints with their reason on the same line. The reason is what lets the agent handle a case the rule did not foresee; without it the rule is applied literally, including where it does not fit.
- The hard judgment calls in this domain and which way to lean

### What to Exclude
- What a capable agent does unprompted: reading before editing, error handling, being thorough, planning
- General knowledge (how JSON works, what a migration is)
- Human-facing documentation: background, changelog, usage tutorial
- Activation/trigger logic (handled by frontmatter `description`)
- Restatements of the description
- Obvious anti-patterns (only include non-obvious, subtle mistakes)

### Tone
- Plain statements. Capitals, "CRITICAL" and stacked "never" lines made older models comply; current ones over-apply them, turning a narrow rule into rigid behaviour everywhere.
- Describe the wanted outcome. A list of prohibitions against mistakes the agent was not going to make can steer it toward them.
- Prose for behaviour, lists and tables for reference data. Bullets flatten priority and separate rules from their reasons.

### Steps or Goals
- Exact steps where one sequence is safe: deploys, migrations, destructive commands, auth flows
- Outcome, constraints and verification where the work is judgment: review, analysis, writing, debugging. A hand-written script for these is usually worse than the agent's own plan.

### Progressive Loading
- SKILL.md loads in full on every invocation; supporting files load when a phase or route reaches them
- Keep SKILL.md under 500 lines
- **Inline**: what every invocation needs — purpose, variables, constraints, phase and route headers
- **Reference**: what only some runs need — detailed procedures, templates, lengthy examples, lookup tables
- Reference supporting files with: `**Read:** \`path/to/file.md\``
- Do not split only to shorten: a short table every run reads is cheaper inline than as an extra file read

## Content Structure

### Required Section
- **Purpose**: One-liner describing what the skill does. Always present.

### Optional Sections (Weigh Before Including)

- **Variables**: When the skill has configurable options, paths, flags, or settings
  - Internal variables: `SKILL_TOOLS: ${CLAUDE_SKILL_DIR}/tools`
  - User input: `USER_INPUT: $ARGUMENTS` with flags subsection
  - Most skills don't need flags — only add when the skill parses arguments

- **Instructions**: When the skill has constraints, project facts, or decision logic the agent would not infer
  - Use subsections for grouping related rules
  - Each constraint states its reason; drop any line a capable agent would follow anyway

- **Tools**: When the skill invokes executable scripts (py/ts/sh/bun)
  - One entry per tool with the call signature (see Tools Format below)

- **Workflow**: When order matters — steps that fail or do damage out of sequence, or phases gated on an earlier result
  - Number the phases; say what each one must leave true before the next starts
  - Each phase references a supporting file if its detail is only needed in that phase
  - Phases MAY invoke Tools by name
  - Skip for judgment work — see Steps or Goals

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
| `cookbook/` | Cookbook routes need procedures too long to read on every run | Route procedure files |
| `prompts/` | Skill needs reusable prompt templates | Template files |
| `tools/` | Skill needs executable scripts | TypeScript with Bun (preferred), bash, python scripts |
| `templates/` | Skill generates files from boilerplate | Template files |
| `workflows/` | Multi-phase processes need detailed steps | Phase procedure files |

### Rules
- Do not create empty directories
- A lone reference file sits beside SKILL.md instead of in a directory of its own; scripts always go in `tools/`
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
- **Stripping the reason off a constraint**: "Never push to `main`" reads as tidier than "Push to a branch — `main` deploys on every commit", but only the second tells the agent what to do about a hotfix.
- **Scripting judgment work**: Numbered steps for a review or an analysis freeze one plan into every run. State what a good result contains and how to check it.
- **Human docs in the body**: Background, changelog and usage tutorials belong in a README; the body is for what the agent needs while working.
- **Treating `allowed-tools` as a restriction**: It pre-approves tools; it does not limit them. List what the skill routinely runs so it does not stall on prompts, and keep broad grants such as bare `Bash` for skills that need them — a checked-in skill grants itself that access on every machine that runs it.
- **Putting trigger terms in the body**: The `description` field handles activation. Body instructions are for execution.
- **Putting execution tactics in the description**: The description costs every session's context; the body costs nothing until invoked. By the time a tactic is needed, the body is loaded.
- **Creating skills that duplicate built-in commands**: Check if Claude Code already handles it natively.
- **Using `agent: Plan` when skill writes files**: Plan agent is read-only. Use `general-purpose` or omit.
- **Re-declaring tool invocations in Cookbook or Workflow bodies**: A tool's call signature lives in the Tools section, once. Routes and phases reference tools by name only — they do not restate the command, args, or arg parsing.
- **Putting executable-script logic in a Cookbook procedure file**: If the work is `tools/foo.py`, write the script. Do not write a `cookbook/foo.md` that tells the agent to run inline Python via `python -c`.
- **Writing argument-parsing instructions for skill input**: Skills are read by an LLM, not exec'd by a shell. `$ARGUMENTS` is a freeform sentence the agent interprets, not `argv`. The Tools section's `Args` field plus each tool's `Triggers` already tell the agent what to extract; an Argument Parsing / Input Resolution section restates default LLM behavior and adds noise. Only write parsing rules when the extraction is genuinely non-obvious (e.g. "treat any 36-char hex as `txn_no`, not `merchant_txn_no`").
