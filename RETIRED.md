# Retired

Removed because a current model does the job as well or better without them, or because they are no longer used. Everything is still in git; each section names the last commit that has its items.

```bash
git checkout <commit> -- skills/<name>        # or commands/<name>.md, agents/<name>.md
```

## 2026-12-30

Last commit with these: `1787304`.

| Name | Kind | What it did | Why retired |
|------|------|-------------|-------------|
| `gen-guidelines` | skill | Generated a coding-guidelines skill from a codebase or from architecture templates (Go, Python, TS, React Native) | General knowledge; version pins had aged |
| `gen-testing` | skill | Generated a testing skill from a project's test patterns and environment | General knowledge. One house rule in it: test DB uses the same engine as production, no SQLite stand-in |
| `commit` | skill | Staged files and wrote a conventional commit | Contradicted the commit style in the global CLAUDE.md, which is now the only source |
| `codanna` | skill | Semantic code search through the codanna CLI | No longer used |
| `codex-cli` | skill | Dispatched tasks to Codex in a tmux pane | No longer used |
| `codex-worker` | agent | Supervised `codex-cli` tasks | No longer used |
| `wp-audit` | skill | Audited a WordPress export (SEO, content, plugins, funnel) | No longer used |
| `wp-to-astro` | skill | Converted a WordPress export into an Astro site | No longer used |
| `wp-migrate` | command | Ran `wp-to-astro` then `funnel-review` | No longer used |
| `gen-sdk-agent` | skill | Scaffolded an agent for the SDK Agents workflow engine | No longer used |
| `gen-makefile` | command | Generated a Makefile for container projects | Model does this from the request |
| `gen-justfile` | command | Generated a justfile for container projects | Model does this from the request |
| `convert-make-to-just` | command | Converted a Makefile to a justfile | Model does this from the request |
| `gen-docker-setup` | command | Generated Dockerfile, compose files and a build-and-push script (registry `ghcr.io/cgycgy`) | Model does this from the request |
| `gen-build-tester` | command | Generated a build-only reporting agent | Model does this from the request |
| `gen-scout` | command | Generated a `/scout` exploration command | Superseded by the built-in Explore agent |
| `update-docs` | command | Rewrote docs to match recent changes | Model does this from the request. Two house rules in it: docs describe the current state with no changelog sections, and link to code instead of pasting it |
| `gen-prompt` | skill | Structured an idea into a prompt or saved command under a fixed section standard | Model writes prompts from the request; the command-file facts moved into `gen-skill` |
| `astro-setup` | skill | Copied a bun + nginx Dockerfile for an Astro site, then handed off to `coolify-setup` | Only the Dockerfile choice was durable; the deployment manager generates that Dockerfile now |
| `coolify-setup` | skill | Set up a project's first Coolify deployment by hand: `deploy/` scaffold, app, env vars, DNS, `deploy.sh`, optional GitHub Actions workflow | The `deploy-via-manager` skill does all of it and overwrites hand-written files. Its two config tools moved into `coolify` |
| `team` | command | Spawned a `TeamCreate` team with a handoff chain | `TeamCreate` no longer exists, and the command forbade the `Agent` tool that replaced it |
