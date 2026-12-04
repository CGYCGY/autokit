---
name: gen-skill
description: Creates, generates, and updates Claude Code skills from user ideas. Use when user asks to "create skill", "generate skill", "update skill", "modify skill", "new skill", or describes a skill idea.
argument-hint: [--file | --simple | --output] <skill idea or update description>
allowed-tools: Read, Write, Edit, Glob, Grep, Bash
user-invocable: true
---

# Skill Generator

## Purpose

Generate or update Claude Code skills from user ideas, producing well-structured SKILL.md files with optional supporting directories.

## Variables

USER_INPUT: $ARGUMENTS

### Flags
- `--file` or `-f`: (default) Save to `.claude/skills/<skill-name>/SKILL.md` with supporting dirs
- `--simple` or `-s`: Single SKILL.md only, no subdirectories
- `--output` or `-o`: Display generated content without saving files

## Instructions

### Operation Detection

- **Create**: No existing skill with that name in `.claude/skills/`
- **Update**: Existing skill found, or user says "update", "modify", "change", "fix"
- For updates: read existing SKILL.md first, apply only requested changes, preserve unchanged sections

### Size & Progressive Loading

- SKILL.md loads in full on every invocation; supporting files load only when a phase or route reaches them. Inline what every invocation needs. Move out what only some routes need — long procedures, lookup tables, templates, full examples — and reference it with `**Read:** \`path/to/file.md\``
- Hard max 500 lines. A SKILL.md much past 150 lines usually has reference material inlined.
- Do not split content only to shorten the file: a short table every run needs is cheaper inline than as an extra read.

### Writing the Body

The reader is a capable agent that starts with none of the author's context. Spend lines on what it cannot work out for itself:

- Project facts: paths, commands, environments, naming, where things live
- What done looks like and how to check it (a command to run, a state to observe)
- Constraints, each with its reason on the same line: "deploy from `main` only — the pipeline tags releases off it". A rule with its reason is applied correctly in cases the rule did not anticipate; a bare rule is applied literally everywhere.
- The judgment calls that are hard in this domain, and which way to lean

Leave out what the agent does anyway (read before editing, handle errors, be thorough) and general knowledge it already has. Write at normal volume: capitals and "CRITICAL" markers make current models over-apply a rule, so keep emphasis for an instruction that testing showed was being missed.

### Description Writing

- Format: `<what it does>. <when to use it>.`
- State when it applies as an intent, in the user's vocabulary: "Use when the user wants a DNS record added or a domain pointed at a deployment"
- A few quoted phrases the user really says are fine, in `description` or `when_to_use`. Do not pad with synonyms (create/generate/make/build): Claude matches on meaning, and every phrase is loaded into every session.
- Always quote wording the intent would not predict: project jargon, a product name, a shorthand the user actually types
- Description loads into every session's skill listing; the body loads only on invocation. Trigger-matching only — execution tactics, warnings and how-to go in the body.
- Target 1-3 sentences; 1024 characters is a hard cap, not a budget

### Section Weighing

Evaluate the user's idea and include only relevant sections:

- **Variables**: Include when idea mentions configurable options, models, flags, toggles, settings
- **Instructions**: Include when idea has rules that override LLM defaults or encode non-obvious project facts (e.g. "always run from project root", "do not summarize tool output"). Skip when the rule is something a competent agent would do anyway.
- **Tools**: Include when the skill invokes executable scripts (py/ts/sh/bun). Each tool gets one entry with its call signature. Cookbook routes and Workflow phases reference these by name.
- **Workflow**: Include when order matters — steps that fail or do damage out of sequence (build → migrate → deploy), or phases gated on an earlier result. For judgment work (review, analysis, writing) put the outcome, constraints and verification in Instructions instead: the agent's own plan beats a script it has to follow. Phases MAY reference Tools by name.
- **Cookbook**: Include when there are conditional branches the agent picks between. Routes MAY reference Tools by name.

### Subsection Formatting

- Use `- **Bold Label**:` for simple groupings within a section (2-4 items, no deep nesting)
- Use `### Heading` for substantial content blocks (5+ items, nested content, multi-paragraph)

### Cookbook Format (Fixed)

Every cookbook route must follow:
```
### Route Name
- **IF:** <condition>
- **THEN:** <action> (MAY reference a tool by name, e.g. "run `build` tool with --release")
- **EXAMPLES:** <trigger phrases>
```

### Tools Format (Fixed)

Every tool entry must follow:
```
### tool-name
- **Run:** `<exact command with placeholders for args>`
- **Args:** `<arg-name> (<type>, required|optional)` — repeat per arg, or `none`
- **Does:** <one sentence>
- **Triggers:** "<phrase>", "<phrase>"
```

The actual implementation lives in `tools/<name>.<py|ts|sh>`.

### Supporting Directories

Match directory type to content type — do not dump everything into one folder:
- `reference/`: Lookup material — interfaces, type tables, configuration docs, API specs
- `workflows/`: Step-by-step procedures, checklists, multi-phase processes
- `templates/`: Scaffolds and boilerplate to copy/fill
- `cookbook/`: Detailed procedure files for cookbook routes
- `prompts/`: Reusable prompt templates
- `tools/`: Executable scripts — TypeScript with Bun (preferred), bash, python

Create only when needed. No empty directories. A lone reference file sits beside SKILL.md instead of in a directory of its own; scripts always go in `tools/`.

### Config & Gitignore

- Committed config in a skill dir must be `<name>.example` (`.env.example`, `.env.staging.example`, `config.json.example`). Never commit the real file — the skill body tells the agent to copy from `.example` when the real file is missing.
- Generate `.claude/skills/<name>/.gitignore` ONLY when the skill has `tools/` or config files — assemble patterns per `best-practices.md`. Prose-only skills get none.
- Runtime dirs (`logs/`, `state/`, `dist/`) appear at runtime and are gitignored — never scaffold them at generation time.

### Anti-patterns

- Do not generate activation/trigger sections in the body (frontmatter handles this)
- Do not put execution tactics in the description (it costs every session; the body is free until invoked)
- Do not write human-facing documentation in the body (background, changelog, usage tutorial). A constraint's reason is not documentation — it stays.
- Do not script judgment work as numbered steps, or restate what a capable agent does unprompted
- Do not duplicate what the description already says
- Do not create empty supporting directories
- Do not commit real config files — ship `*.example` only; each real name gets an ignore line in `.gitignore`
- Do not dump all supporting files into one directory type (match dir to content type)
- Do not re-declare a tool's invocation inside Cookbook routes or Workflow phases — define it once in the Tools section and reference by name

## Workflow

### Phase 1: Parse & Classify

1. Parse user arguments for skill idea and flags (`--file`, `--simple`, `--output`)
2. Determine operation: create or update
3. For updates: read existing `.claude/skills/<skill-name>/SKILL.md`
4. Scan recent conversation for context the user implicitly references:
   - Phrases like "what we discussed", "as before", "the same way", "what i said earlier" → look back through prior turns
   - Look for: language/runtime choices (uv, bun, bash, python), file/path constraints, architectural decisions, things the user explicitly rejected, format preferences
   - Treat anything found as a requirement of the generated skill — the user already decided it
5. If idea is still vague after the conversation scan, ask user to clarify each missing dimension explicitly:
   - **Purpose**: what specific problem does this skill solve?
   - **Triggers**: what would the user say to invoke it?
   - **Inputs**: what information does the skill need?
   - **Outputs**: files, terminal output, both?
   - **Tools vs Procedures**: does the skill invoke executable scripts (Tools) or have the agent follow prose steps (Cookbook/Workflow), or both?
   Do not generate until Purpose and Triggers are clear.

### Phase 2: Load References

1. **Read** `reference.md` for available frontmatter fields and string substitutions
2. **Read** `best-practices.md` for skill-specific conventions
3. **Read** `templates.md` for structure templates
4. **Read** `examples.md` for reference patterns

### Phase 3: Weigh Sections & Plan Loading

Based on the user's idea, determine which sections to include:

1. Analyze idea for configurable options -> Variables
2. Analyze idea for constraints and project facts, each with its reason -> Instructions
3. Analyze idea for order-dependent steps -> Workflow
4. Analyze idea for conditional branches -> Cookbook
5. For each section, split inline vs reference: needed on every invocation → inline; needed only by some phases or routes → supporting file
6. Plan supporting directory structure (match dir type to content type)

### Phase 4: Generate Skill

1. Compose YAML frontmatter (name, description, and relevant optional fields from `reference.md`)
2. Write Purpose section (one-liner)
3. Write included sections per Writing the Body; use `**Read:** \`path/to/file\`` for reference content
4. Create supporting files grouped by type (reference/, workflows/, templates/, etc.)
5. Generate `.gitignore` when the skill has `tools/` or config files (patterns from `best-practices.md`)
6. Apply output mode (`--file`, `--simple`, or `--output`)

### Phase 5: Validate

1. Run through `validation-checklist.md` checks
2. Verify YAML frontmatter format
3. Verify line count under 500
4. Verify description format and length
5. Confirm file location with user
6. Suggest testing: "Try invoking with: /skill-name <test input>"

## Cookbook

### Simple Skill (No Subdirs)

- **IF:** Idea is straightforward, single-purpose, few rules
- **THEN:** Generate single SKILL.md with inline content, suggest `--simple` if not set
- **EXAMPLES:** "create a skill that formats JSON", "make a lint skill"

### Complex Skill (With Subdirs)

- **IF:** Idea has multiple modes, phases, templates, or extensive logic
- **THEN:** Generate SKILL.md + supporting directories (cookbook/, prompts/, workflows/, etc.)
- **EXAMPLES:** "create a skill that generates API documentation with multiple output formats"

### Toolkit Skill (Tools Only)

- **IF:** Idea describes one or more executable scripts (py/uv, ts/bun, sh/bash) with no prose-procedure branching, OR conversation scan reveals user wants real script files
- **THEN:** Generate SKILL.md with a Tools section (no Workflow, no Cookbook), plus a `tools/` directory with stub script files in the requested runtime. Use the Toolkit template from `templates.md`.
- **EXAMPLES:** "create a test skill that calls service X via uv", "make me a toolkit for ops scripts"

### Hybrid Skill (Tools + Workflow/Cookbook)

- **IF:** Idea has executable scripts AND sequential phases or conditional branches
- **THEN:** Generate SKILL.md with Tools section AND Workflow/Cookbook that reference tools by name. Use the Hybrid template from `templates.md`.
- **EXAMPLES:** "create a deploy skill that builds then pushes", "skill that lints with rustfmt or biome depending on file type"

### Update Existing Skill

- **IF:** User says "update", "modify", "change", "fix" and skill name matches existing
- **THEN:** Read existing skill, apply changes, preserve unchanged sections
- **EXAMPLES:** "update my deploy skill to add a staging flag", "modify test-runner to support parallel mode"

### Display Only

- **IF:** `--output` flag is set
- **THEN:** Print generated content to chat without writing files
- **EXAMPLES:** "generate a skill for X --output", "show me what a deploy skill would look like"

## Supporting Files

- `reference.md` - All frontmatter fields and string substitutions available for skills
- `best-practices.md` - Skill authoring conventions and rules
- `validation-checklist.md` - Pre and post-generation validation
- `examples.md` - Example skill generations for reference
- `templates.md` - Skill structure templates (minimal, standard, full)
- `claude-docs.md` - Official documentation URLs (for updating gen-skill itself, not used during generation)

## Report

- Show created file structure (tree format)
- Confirm file location
- Summarize which sections were included and why
- Suggest testing: "Try invoking with: `/skill-name <test input>`"

## Key Principles

1. **Context Over Rules**: Spend lines on what the agent cannot infer; cut what it does anyway
2. **Reasons With Constraints**: Every constraint carries its reason
3. **Progressive Loading**: Inline what every run needs, reference the rest
4. **One Skill = One Capability**: Each generated skill should do one thing well
5. **Anti-patterns Only Non-obvious**: Do not list obvious opposites of good practices
