# Skill Generation Examples

These show the shape of a good result, not text to copy. Match section choice and depth to the idea in front of you.

## Example 1: Simple Skill (No Variables, No Workflow)

**User request:** "Create a skill that formats JSON files"

**Generated output:**

```markdown
---
name: json-formatter
description: Formats JSON and JSONC files with consistent indentation and key order. Use when the user wants JSON files formatted, prettified or normalised.
allowed-tools: Read, Write, Bash, Glob
user-invocable: true
---

# JSON Formatter

## Purpose

Format JSON files to the project's canonical form: 2-space indent, sorted keys, trailing newline.

## Instructions

- Sort keys at every nesting level — diffs stay small when two people add keys to the same object.
- Keep comments in `.jsonc` files. A plain JSON parser drops them, so use a comment-preserving one.
- Leave lockfiles and other generated JSON alone — their own tools rewrite them, and the churn buries real changes in a diff.
- A file that fails to parse is reported, never rewritten.

## Report

- Files changed, and files skipped with the reason
```

**Why this works:**
- No Workflow — find, read, parse, write is what the agent does anyway; scripting it adds nothing
- Every rule carries the reason, so the agent can decide an unlisted case (a generated `.json` it has not seen before)
- The description names the intent once instead of listing synonyms

---

## Example 2: Skill with a Tool and an Order-Dependent Workflow

**User request:** "Create a skill that sets up Cloudflare DNS records for a project"

**Generated output:**

```markdown
---
name: dns-setup
description: Creates Cloudflare DNS records for project domains. Use when the user wants a DNS record added or changed, or a domain pointed at a deployment.
allowed-tools: Bash, Read, Write
user-invocable: true
---

# DNS Setup

## Purpose

Create and manage Cloudflare DNS records for project domains.

## Variables

SKILL_TOOLS: ${CLAUDE_SKILL_DIR}/tools
CONFIG_FILE: deploy/.env.deploy

## Instructions

- CLOUDFLARE_ZONE_ID and DOMAIN live in CONFIG_FILE. If the zone ID is missing, ask the user — a guessed zone creates the record under the wrong domain.
- Default to CNAME; use an A record only when the target is an IP address.
- A record is live the moment it is created, so show type, name and target and get a yes first.

## Tools

### create-record
- **Run:** `bash ${SKILL_TOOLS}/create-record.sh "$TYPE" "$SUBDOMAIN" "$TARGET"`
- **Args:** `type (str, required)`, `subdomain (str, required)`, `target (str, required)`
- **Does:** Creates one DNS record in the configured zone.
- **Triggers:** "add a record", "point the domain"

## Workflow

Order matters: config is read before anything is created, and written back only once the record resolves.

1. Read CONFIG_FILE
2. Run `create-record`
3. Confirm the record resolves: `dig +short <name>` returns the target
4. Write the new DOMAIN value to CONFIG_FILE

## Report

- The record created (type, name, target) and the `dig` result
```

**Why this works:**
- Workflow is justified: updating config before the record resolves would leave the project pointing at a dead name
- Step 3 gives the agent a concrete check for "done"
- The command lives once in Tools; the Workflow refers to it by name
- Variables are internal paths, not user flags — the skill gathers input conversationally

---

## Example 3: Complex Skill with Flags and Supporting Files

**User request:** "Create a skill that generates API documentation from code comments, supporting OpenAPI, GraphQL, and gRPC with multiple output formats"

**Generated output (SKILL.md):**

```markdown
---
name: api-docs
description: Generates API documentation from OpenAPI, GraphQL or gRPC definitions as Markdown, HTML or JSON. Use when the user wants API docs or an API reference generated or exported.
argument-hint: [--type openapi|graphql|grpc] [--format md|html|json]
allowed-tools: Read, Write, Bash, Glob, Grep
user-invocable: true
---

# API Documentation Generator

## Purpose

Extract API definitions from source and generate formatted documentation under `docs/api/`.

## Variables

USER_INPUT: $ARGUMENTS

### Flags
- `--type`: API type (`openapi`, `graphql`, `grpc`). Auto-detected if omitted.
- `--format`: Output format (`md`, `html`, `json`). Default: `md`.

## Instructions

- The definition files are the source of truth. Document what they declare; where a comment disagrees with the definition, follow the definition and list the mismatch in the report.
- If more than one API type is present and `--type` is not set, ask which to document — merging them produces a reference nobody can navigate.
- `docs/api/` is generated output: overwrite it freely, and never hand-edit files there.
- Done means every public endpoint, type or service in the definitions appears in the output. Count both sides and compare.

## Cookbook

### OpenAPI / REST
- **IF:** `openapi.yaml` or `swagger.json` exists, or `--type openapi`
- **THEN:** **Read:** `cookbook/openapi.md`
- **EXAMPLES:** "document the REST API"

### GraphQL
- **IF:** `*.graphql` schema files exist, or `--type graphql`
- **THEN:** **Read:** `cookbook/graphql.md`
- **EXAMPLES:** "generate schema docs"

### gRPC
- **IF:** `*.proto` files exist, or `--type grpc`
- **THEN:** **Read:** `cookbook/grpc.md`
- **EXAMPLES:** "document the proto services"

## Supporting Files

- `cookbook/openapi.md`, `cookbook/graphql.md`, `cookbook/grpc.md` - Per-type extraction details
- `templates/markdown.template.md`, `templates/html.template.md` - Output templates

## Report

- Generated file tree and location
- Counts: items in the definitions vs items documented
- Comment/definition mismatches found
```

**Why this works:**
- Flags are justified — the user picks between real modes
- Cookbook, not Workflow: the work branches by API type, and within a branch the agent can plan its own extraction
- Per-type detail sits in `cookbook/` because any one run reads only one of the three files
- "Done" is a count the agent can verify, not "generate documentation"
- No `context: fork` — the skill may need to ask which API type to document

---

## Example 4: Updating an Existing Skill

**User request:** "Update my json-formatter skill to support YAML files too"

**Process:**

1. Read existing `.claude/skills/json-formatter/SKILL.md`
2. Identify what needs to change based on the request
3. Apply only the requested changes, preserve everything else

**What changes and what doesn't:**

- **Frontmatter `description`**: Widen the intent to cover YAML
- **Purpose**: Update if the one-liner no longer covers the expanded scope
- **Instructions**: Add what differs for YAML (comment handling, anchors), each with its reason
- **Everything else**: Untouched

**Update rules:**
- Read the existing file before modifying
- Only change what the user asked for — don't restructure or "improve" other sections
- Update frontmatter `description` when scope changes
- If the new capability creates a new execution path, add a Cookbook route
- If it needs new config, add to Variables

---

## Common Patterns

### Referencing Existing Project Features

When the skill needs to interact with existing project structure:

```markdown
## Instructions

### Project Detection
- Check for `package.json` -> Node.js project
- Check for `go.mod` -> Go project
- Check for `pyproject.toml` -> Python project
- If not detected, ask user
```

### Handling Vague Requests

When the user's idea is too vague to generate a quality skill, ask about:

1. **Purpose**: "What specific problem does this skill solve?"
2. **When**: "In what situation should it kick in?"
3. **Inputs**: "What information does the skill need from you?"
4. **Outputs**: "What should the skill produce? Files, terminal output, both?"
5. **Done**: "How would you check that it worked?"

Do not generate until at least purpose and when-to-use are clear.

### Multi-Skill Composition

When a skill should hand off to another skill:

```markdown
## Report

- Summarize what was generated
- Offer the `testing-generator` skill as a follow-up
```
