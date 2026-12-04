# Prompt Best Practices

## Frontmatter (Saved Prompts Only)

### Format Rules
- Delimit with `---` on its own line (top and bottom)
- Use spaces, never tabs
- Boolean values are lowercase: `true` / `false`
- No frontmatter for display-only prompts

### Recommended Fields
- `description`: What it does + when to use it
- `argument-hint`: When prompt takes `$ARGUMENTS`

## Naming (Saved Prompts)

- Lowercase only
- Hyphens for word separation
- Descriptive and concise: `gen-makefile`, `update-docs`, `check-deps`
- Avoid generic names: `helper`, `run`, `do`

## Description Writing

### Format
```
<What it does>. <When to use it>.
```

### Rules
- First sentence: what the prompt does (action-oriented)
- Second part: when to use it, stated as the user's intent
- Maximum 1024 characters
- Be specific, not generic

## Prompt Quality

### Core Principle
The reader is a capable agent that has none of the author's context. A line earns its place by telling it something it could not work out alone.

### Writing Style
- Say what is wanted and why, in plain statements. The purpose behind a request shapes the result more than a list of rules does.
- Give each constraint its reason on the same line — the reason is what lets the agent handle a case the rule did not foresee
- Describe the wanted outcome instead of listing prohibitions; a ban on a mistake the agent was not going to make can steer it toward it
- Normal volume: capitals, "CRITICAL" and stacked "never" lines make current models over-apply a rule

### What to Include
- What the result is for and who reads it
- Project facts the agent cannot infer: paths, commands, conventions
- Constraints with reasons
- What done looks like and how to check it
- Input handling (`$ARGUMENTS` when needed)

### What to Exclude
- What a capable agent does unprompted, and general knowledge it already has (a list of common vulnerability classes, how to read a diff)
- Generic boosters: "be thorough", "make it good", "think carefully"
- Numbered steps for judgment work
- Restatements of the purpose

## Content Structure

### Single File Only
- Prompts are always single `.md` files
- No supporting directories
- No referenced external files
- If content needs supporting files, it should be a skill

### Size Limit
- Maximum 500 lines
- If exceeding this, suggest gen-skill instead

### Section Order
```
Purpose > Variables > Instructions > Workflow > Output Contract
```

### Section Weighing
- **Most prompts**: Purpose + Instructions
- **With input**: Add Variables
- **With order-dependent steps**: Add Workflow
- **With a required result shape**: Add Output Contract
- **Too complex?**: Suggest gen-skill

## Output Contract

### Rules
- Include when the result has a required shape: it is parsed, pasted somewhere, compared across runs, or handed to another agent
- Skip when a direct answer in chat is the goal — a contract there only adds ceremony to the reply
- Lead with what the reader acts on (the verdict, the file written), then the support
- Add `### On Failure` when a partial result is plausible and the reader needs to know what is missing
- Format is flexible — whatever fits the prompt's domain

## `$ARGUMENTS` Handling

### When to Include
- Prompt needs user-specified input (file path, name, option)
- Prompt behavior changes based on what the user provides

### When to Skip
- Prompt operates on current project/context
- No user input needed — prompt does the same thing every time

### Frontmatter Pairing
- If `$ARGUMENTS` is used, add `argument-hint` to frontmatter (saved prompts only)
- Use `<required>` and `[optional]` notation in hint

## Anti-patterns

- **Adding Cookbook sections**: Prompts don't have conditional branches. Use gen-skill for that.
- **Creating supporting files**: Prompts are single-file. Use gen-skill for multi-file.
- **Over-engineering**: A prompt is not a skill. Keep it focused and simple.
- **Output Contract by reflex**: A contract on a prompt whose answer is a plain reply adds boilerplate to every run. Add it when the shape matters.
- **Listing what the agent already knows**: A checklist of generic review points displaces the two project-specific things the user actually cares about.
- **Adding frontmatter to display-only prompts**: Only saved prompts get frontmatter.
