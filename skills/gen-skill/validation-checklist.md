# Skill Validation Checklist

## Pre-Creation Checks

- [ ] `best-practices.md` read and understood
- [ ] `reference.md` reviewed for available frontmatter fields and substitutions
- [ ] `examples.md` reviewed for reference patterns
- [ ] Skill idea is clear enough to proceed (asked user for clarification if vague)
- [ ] Operation type confirmed: create or update

## Pre-Update Checks (Updates Only)

- [ ] Existing `.claude/skills/<skill-name>/SKILL.md` read in full
- [ ] Changes requested by user are clearly understood
- [ ] Unchanged sections identified and will be preserved
- [ ] Supporting files checked for impact of changes

## YAML Frontmatter Validation

- [ ] Opens with `---` on its own line
- [ ] Closes with `---` on its own line
- [ ] No tabs used (spaces only)
- [ ] Consistent indentation (2 spaces for nested values)
- [ ] `description` field present
- [ ] No trailing spaces after values
- [ ] Boolean values are lowercase: `true` / `false`

## Naming Validation

- [ ] All lowercase
- [ ] Hyphens for word separation (no underscores, no spaces, no dots)
- [ ] Maximum 64 characters
- [ ] Descriptive and specific (not `helper`, `utils`, `tool`)
- [ ] No redundant suffix (`-skill`, `-tool`)
- [ ] Name matches directory name in `.claude/skills/`

## Description Validation

- [ ] First sentence describes what the skill does (action verb)
- [ ] Second part states when to use it, as the user's intent
- [ ] No execution tactics, warnings, or how-to (trigger-matching only — tactics live in the body)
- [ ] 1-3 sentences; under 1024 characters total
- [ ] Specific, not generic ("Runs Go tests with coverage" not "Tests code")
- [ ] Does not simply repeat the skill name
- [ ] Quoted phrases are ones the user really says, not padded synonyms

## Optional Fields Validation

### allowed-tools
- [ ] Lists the tools the skill routinely uses, so it does not stall on permission prompts
- [ ] All listed tools are valid Claude Code tool names
- [ ] Not used as a restriction (it pre-approves; `disallowed-tools` restricts)

### context
- [ ] `fork` only for self-contained work — a fork starts without the conversation history
- [ ] Omitted when the skill reads earlier turns or may need to ask the user something

### agent
- [ ] Only set when `context: fork` is present
- [ ] `Plan` only for read-only skills (no Write/Edit)
- [ ] `general-purpose` or omitted for skills that write files

### effort
- [ ] Valid value: `low`, `medium`, `high`, `xhigh`, or `max`

### user-invocable
- [ ] `true` if user should trigger via `/skill-name`
- [ ] `false` if only invoked by other skills/agents

### disable-model-invocation
- [ ] `true` only for skills with side effects user should control (deploy, commit, send)
- [ ] `false` or omitted for normal skills

### hooks
- [ ] Hook commands are valid and tested
- [ ] Hook triggers are appropriate (`PreToolUse`, `PostToolUse`, `Stop`)

## File Location Validation

- [ ] Skill directory: `.claude/skills/<skill-name>/`
- [ ] Main file: `.claude/skills/<skill-name>/SKILL.md`
- [ ] Directory name matches `name` field in frontmatter
- [ ] For `--simple` mode: single SKILL.md, no subdirectories
- [ ] For `--output` mode: no files written, content displayed in chat

## Content Validation

### Purpose
- [ ] Present (required)
- [ ] One-liner (1-2 sentences max)
- [ ] Describes what the skill does, not how

### Variables (if present)
- [ ] Internal variables use `${CLAUDE_SKILL_DIR}` for skill-relative paths
- [ ] Flags listed under a `### Flags` subsection (if applicable)
- [ ] Variables are actually used in workflow/instructions
- [ ] Most skills don't need flags — only present when skill parses arguments

### Instructions (if present)
- [ ] Each constraint states its reason
- [ ] No line restates what a capable agent does unprompted
- [ ] No capitals or "CRITICAL" markers used for emphasis
- [ ] No human-facing documentation (background, changelog, tutorial)
- [ ] Subsection formatting is consistent (all `- **Bold**:` or all `###`)

### Workflow (if present)
- [ ] Present because order matters, not to script judgment work
- [ ] Phases are numbered sequentially
- [ ] Each phase has a clear outcome
- [ ] References to supporting files use: `**Read:** \`path/to/file.md\``
- [ ] Detail needed only inside one phase lives in that phase's supporting file

### Cookbook (if present)
- [ ] Every route follows IF-THEN-EXAMPLES format
- [ ] IF conditions are observable/testable (not vague)
- [ ] THEN actions are specific and actionable
- [ ] EXAMPLES are natural user phrases
- [ ] Route names are descriptive

### Report (if present)
- [ ] Defines what to show user after execution
- [ ] Consistent output format

### Supporting Files
- [ ] All referenced files actually exist
- [ ] No empty directories created
- [ ] No directory holding a single reference file (place it beside SKILL.md; `tools/` excepted)
- [ ] File references are one level deep (no nested subdirectories)
- [ ] File names are descriptive (`detect-environment.md`, not `step1.md`)

### Config & Gitignore
- [ ] `.gitignore` present iff skill has `tools/` or config files
- [ ] All committed config is `*.example`; each real name has an ignore line in `.gitignore`
- [ ] `!*.example` negation comes after the config ignore patterns
- [ ] No runtime dirs scaffolded (`logs/`, `state/`, `dist/`)

## Size & Progressive Loading Validation

- [ ] SKILL.md under 500 lines
- [ ] Everything inline is needed on every invocation
- [ ] Content only some phases or routes need (type defs, lookup tables, full examples) is in supporting files
- [ ] Supporting files are referenced with `**Read:** \`path/to/file\``
- [ ] Supporting directories match content type (reference/, workflows/, templates/ — not all in one folder)

## Final Checks

- [ ] Skill created/updated successfully (files written without errors)
- [ ] File location confirmed to user
- [ ] Testing suggestion provided: "Try invoking with: `/skill-name <test input>`"
- [ ] No activation/trigger logic in the body (handled by frontmatter)
- [ ] No duplicate content between description and body
- [ ] No obvious anti-patterns from `best-practices.md`

## Quick Red Flags

Stop and fix if any of these are true:

- Description is just the skill name restated
- Cookbook routes use vague conditions: "IF: user wants X"
- SKILL.md exceeds 500 lines with no supporting files
- Variables are listed but never referenced in workflow/instructions
- Multiple unrelated capabilities crammed into one skill
- Description does not say when the skill applies
- A constraint with no reason beside it
- Numbered steps scripting work that is a judgment call
- Tabs used anywhere in YAML frontmatter
- Supporting files referenced but not created
- Empty directories exist in the skill folder
- Real config file (`.env`, `config.json`) committed instead of its `*.example` form
- `agent: Plan` used but skill writes files
- All supporting files dumped into a single directory type (should match content type)
- SKILL.md inlines long reference material that only some routes read
