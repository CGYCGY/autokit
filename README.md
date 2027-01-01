# autokit

A personal library of Claude Code skills and config for development workflows.

---

## Skills

| Name | Description | Requires |
|------|-------------|----------|
| `api-testing` | Calls a project's REST API through the `api-call` CLI, which handles login, token refresh and auth headers. | — |
| `cloudflare` | Manages Cloudflare DNS records and Zero Trust tunnels (cloudflared) through the API. | — |
| `cloudflare-tunnel-coolify` | Puts a Coolify VPS behind a Cloudflare Tunnel so ports 80/443 can be closed - tunnel, cloudflared as a Coolify service, ingress routes, DNS swap, firewall checklist. | `cloudflare`, `coolify`, `coolify-setup` |
| `coolify` | Operates Coolify through its API outside of a deploy - app logs, env vars, deployment status, domain, resource limits, one-click services, extra apps in a project. Use when the user wants to inspect or change something on Coolify; deploying a project is deploy-via-manager's job. | — |
| `convex-workos-setup` | Connects a project to the shared WorkOS account and the Convex team: creates the Convex project and deployments, registers the WorkOS redirect and webhook, fills env on both sides. Config comes from the vault. | — |
| `discuss` | Holds the conversation in discussion mode: investigate and answer, change nothing until `go`. | — |
| `expo-cloud-mac-builds` | Environment-level failures when building or running an Expo + EAS app, especially on a rented/cloud Mac over SSH (Metro unreachable, Apple login or PREPARE_CREDENTIALS failures, brew missing) and in EAS builds generally (env vars missing or failing validation, Sentry upload phase, offline builds without Metro). | — |
| `frontend-review` | Audits a React + Tailwind theme system against the house rules: semantic tokens, one ThemeProvider, dark-mode contrast, config alignment. | — |
| `funnel-review` | Audits a Malaysian property landing page's sales funnel: CTA variety and tracking, mobile conversion elements, unverified claims. | — |
| `gen-agent` | Creates, updates, or audits Claude Code subagent definitions (`.claude/agents/*.md`). | — |
| `gen-skill` | Creates, updates, or audits Claude Code skills and saved slash commands, including a keep/shrink/retire verdict on existing ones. | — |
| `go` | Ends the discussion and carries out the agreed work to a final report while the owner is away; the thread orchestrates subagents, opens other threads only when needed, and `go hub` queues the work on the dispatch hub. | — |
| `multi-agent-research` | Runs a blind multi-agent research pipeline through T3 Code child agents (Claude, Codex, Antigravity) with a judge, ranker, verifier and HTML report. | — |
| `project-architect` | Generates the foundational docs/ set for a new project (overview, tech stack, data or content model, features, architecture, roadmap) from the owner's stack rulebook and five archetype templates. | — |

---

## Retired

Skills, commands and agents that were removed, with the reason and how to restore each: [RETIRED.md](RETIRED.md).

---

## Config

| Name | Description |
|------|-------------|
| `statusline-command.sh` | Claude Code statusline script. Renders model, context usage, per-turn token detail (I/O/IC/IW with cumulative totals), and session cost. Copy to `~/.claude/statusline-command.sh` and reference from `statusLine.command` in `~/.claude/settings.json`. |
| `workflows/go.md` | The owner's preferences for the `go` skill: what is approved while away, what is never done. Link or copy to `~/.agents/workflows/go.md`. |
