# Prompt Generation Examples

These show the shape of a good result, not text to copy. Match section choice and depth to the idea in front of you.

## Example 1: Simple Prompt (Display Only)

**User request:** "create a prompt to review my PR before submitting"

**Generated output (displayed in chat, no frontmatter):**

```markdown
# PR Review

## Purpose

Review this branch's changes against `main` before a pull request is opened, so reviewers spend their time on design instead of on things I could have caught.

## Instructions

- Review `git diff main...HEAD`, and read enough of the surrounding code to judge each change.
- Look hardest for what a human reviewer would send back: behaviour that does not match the commit messages, missing handling on new failure paths, and leftovers (debug output, commented-out code, stray TODOs).
- Secrets and credentials block submission — once pushed they are in the history for good.
- Match the conventions of the code around each change; do not suggest restyling code the branch did not touch.

## Output Contract

Start with one line: ready to submit, or not and why. Then findings in the order to fix them, each with `file:line` and the fix. If there is nothing to fix, say so.
```

**Why this works:**
- The Purpose says what the review is for, which tells the agent how picky to be
- No Workflow — reviewing a diff is judgment work, and the one command that matters sits in Instructions
- The secrets rule carries its reason, so it is clearly the one blocking item
- A short Output Contract, because the user acts on the verdict line first; no On Failure, since a partial review is not a real case here

---

## Example 2: Saved Prompt with Arguments

**User request:** "create a prompt that generates a README for a project, save it as gen-readme"

**Generated output (saved to `.claude/commands/gen-readme.md`):**

```markdown
---
description: Generates a README.md for a project from its config and layout. Use when a project needs a README written or brought up to date.
argument-hint: [project-path]
---

# README Generator

## Purpose

Write a README.md that lets someone new to the project install it, run it, and find their way around.

## Variables

PROJECT_PATH: $ARGUMENTS

## Instructions

- Work in PROJECT_PATH, or the current directory if it is empty.
- Take every command from the project itself (package scripts, Makefile, justfile, CI config). A README command that does not run is worse than a missing section, so verify the ones that are safe to run.
- Cover what a newcomer needs: what the project is, how to install and run it, how to run the tests, and where the main pieces live. Leave out sections with nothing real to say.
- If a README.md already exists, ask before replacing it — it may hold hand-written content that exists nowhere else.

## Output Contract

### On Success
README.md written at the project root. Report the sections included and which commands were verified by running them.

### On Failure
If the project type or its commands cannot be determined, write what is known, mark the gaps with a visible TODO, and list them.
```

**Why this works:**
- Saved prompt with frontmatter (`description`, `argument-hint`); the description states the intent without a synonym list
- The Purpose defines success from the reader's side, which settles most content decisions
- No Workflow: nothing here breaks if done in a different order
- On Failure is included because a partial README is a real, useful outcome

---

## Example 3: Minimal Prompt (No Variables, No Output Contract)

**User request:** "make a prompt to check for security issues in my code"

**Generated output (displayed in chat):**

```markdown
# Security Check

## Purpose

Find security problems in this project that an attacker could actually use, before the next release.

## Instructions

- Start from how the project is exposed: its entry points (routes, CLI arguments, queue consumers, file uploads) and what an unauthenticated caller can reach. Trace untrusted input from there.
- Rank by exploitability. A reachable injection outranks a theoretical weakness in an internal helper; say which is which.
- Report only what you can point to in the code, with the path an attacker would take. A finding you could not confirm goes in a separate "worth checking" list.
- Check dependencies with the ecosystem's own audit command rather than from memory — advisories change.
```

**Why this works:**
- No list of vulnerability classes: the agent knows them, and the list would only narrow where it looks
- The instructions spend their lines on judgment — where to start, how to rank, what counts as a finding
- No Variables — operates on the current project
- No Output Contract — a ranked answer in chat is the goal

---

## Example 4: Updating an Existing Prompt

**User request:** "update my gen-readme prompt to also generate a CONTRIBUTING.md"

**Process:**

1. Read existing `.claude/commands/gen-readme.md`
2. Identify what needs to change based on the request
3. Apply only the requested changes, preserve everything else

**What changes and what doesn't:**

- **Frontmatter `description`**: Update to mention CONTRIBUTING.md
- **Purpose**: Widen to cover both files
- **Instructions**: Add what CONTRIBUTING.md should draw on (PR templates, branch and commit conventions, CI checks)
- **Output Contract**: Update On Success to mention both files
- **Everything else**: Untouched

**Update rules:**
- Read the existing file before modifying
- Only change what the user asked for
- Update frontmatter `description` when scope changes
- If adding `$ARGUMENTS`, add `argument-hint` to frontmatter too
