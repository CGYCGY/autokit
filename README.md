# autokit

A personal library of Claude Code skills, commands, agents, and config for development workflows.

---

## Skills

| Name | Description | Requires |
|------|-------------|----------|
| `api-testing` | Calls a project's REST API through the `api-call` CLI, which handles login, token refresh and auth headers. | — |
| `astro-setup` | Creates a Dockerfile for an Astro static site (bun + nginx) and delegates hosting, DNS, and first deploy to `coolify-setup`. | `coolify-setup` |
| `cloudflare` | Manages Cloudflare DNS records and Zero Trust tunnels. | — |
| `cloudflare-tunnel-coolify` | Puts a Coolify VPS behind a Cloudflare Tunnel: tunnel, cloudflared service, ingress routes, DNS swap, firewall checklist. | `cloudflare`, `coolify` |
| `coolify` | Operates an existing Coolify app: redeploy, logs, env vars, deployment status. | — |
| `coolify-setup` | First-time Coolify deployment for a Dockerized project, with optional Cloudflare DNS. Requires `deploy/Dockerfile`. | `coolify`, `cloudflare` |
| `expo-cloud-mac-builds` | Gotchas for building and testing an Expo + EAS app on a rented cloud Mac. | — |
| `frontend-review` | Audits a React + Tailwind theme system against the house rules: semantic tokens, one ThemeProvider, dark-mode contrast, config alignment. | — |
| `funnel-review` | Audits a Malaysian property landing page's sales funnel: CTA variety and tracking, mobile conversion elements, unverified claims. | — |
| `gen-agent` | Creates and updates Claude Code agents from user ideas. | — |
| `gen-prompt` | Structures user ideas into prompts and saved commands. | — |
| `gen-skill` | Creates, updates, or audits Claude Code skills, including a keep/shrink/retire verdict on existing ones. | — |
| `multi-agent-research` | Runs a blind multi-agent research pipeline inside Herdr with a judge, ranker, verifier and HTML report. | — |
| `project-architect` | Generates foundational project docs from one of five archetypes, with the stack rules as the source of truth. | — |

---

## Commands

| Name | Description | Requires |
|------|-------------|----------|
| `team` | Spawns a `TeamCreate`-based team to handle the given task. Orchestrates members via `SendMessage` instead of the `Agent` tool. | — |

---

## Retired

Skills, commands and agents that were removed, with the reason and how to restore each: [RETIRED.md](RETIRED.md).

---

## Config

| Name | Description |
|------|-------------|
| `statusline-command.sh` | Claude Code statusline script. Renders model, context usage, per-turn token detail (I/O/IC/IW with cumulative totals), and session cost. Copy to `~/.claude/statusline-command.sh` and reference from `statusLine.command` in `~/.claude/settings.json`. |
