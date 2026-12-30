---
name: project-architect
description: Generates the foundational docs/ set for a new project (overview, tech stack, data or content model, features, architecture, roadmap) from the owner's stack rulebook and five archetype templates. Use when the user is starting a new project and wants its stack chosen, its architecture laid out, or its initial project docs written before development begins.
allowed-tools: Read, Write, Glob, Bash, AskUserQuestion
model: opus
---

# Project Architect

Produce the north-star documents for a new project. Downstream phases (tasks → subtasks → implementation) must align with them, so stop at roadmap level: no tasks, no implementation details.

The stack rules below are binding. Deviate from a default only when a §10 red flag fires or the user overrides it (§15).

## Archetypes (pick exactly one)

The folder is the doc set for that archetype. Templates are in `${CLAUDE_SKILL_DIR}/templates/`.

| Scope (user mental model) | Archetype and folder | When to pick |
|---|---|---|
| Fullstack | `app-convex` | Default for any App project (CRUD, auth, realtime, dashboards). Convex collapses backend+DB+realtime+storage. |
| Fullstack | `app-postgres` | Only when the user explicitly opts out of Convex, or a §10 red flag rules out Convex. |
| Frontend-only | `content` | Marketing site, blog, docs, landing page, SEO-critical, mostly static. Astro. |
| Frontend-only | `frontend-external` | UI consuming an existing/third-party API. No backend in this repo. |
| Backend-only | `service` | Specialist Go/Python service, only with a real §6 trigger; or a small Bun server (§6). |

- **Visualization** is not a separate archetype. Interactive viz (the viz is the product) → `app-convex` (Next.js, not Astro). Embedded viz (charts in a content page) → `content`.
- **Hybrid (app + marketing site)** is two repos per §13, never one `docs/`. Tell the user, and run this skill once per repo: `app-convex` (or `app-postgres`), then `content`.
- **Out-of-rulebook archetype** (MCP server, CLI tool, browser extension, a mobile-only app, etc.): refuse. Tell the user the rulebook does not yet cover it, and that they need to extend this SKILL.md and add a `templates/{archetype}/` folder before re-running.

## Discussion

The rulebook does most of the deciding, so ask only what is needed to classify and to fill the templates.

- Classify (§15), run the §10 check, then state the stack from the archetype's pre-filled `02-tech-stack.md`. Do not ask "what tech do you want?"; the archetype decides.
- Then go from broad to deep, confirming alignment at each level before the next: (1) problem, users, goals, success criteria; (2) core features and constraints; (3) data entities, content collections or API endpoints, depending on the archetype.
- Ask about multiple platforms (webapp + mobile + desktop) only for `app-convex`, `app-postgres` and `frontend-external`. A desktop client is a Tauri shell (§14: never Electron) around a static Vite + React bundle, since Tauri cannot host a server-rendered Next.js app; a desktop-only product is classified by its backend like a web app. A mobile client is allowed only beside a web app, and the user names its stack (§16).
- Write the docs once the user confirms ("Generate docs").

## Stack Rules

### §1 — Meta-principles

1. **Ladder pattern.** Start with what is already in the stack. Climb tiers only when the user describes a concrete requirement the current tier cannot meet, never on hypothetical future need ("might need X someday").
2. **Defaults are rules.** Do not propose alternatives unless a §10 red flag fires. An alternative that a template row names is used only when that row's condition holds; say so when taking it. Do not hedge with "consider" language.
3. **Polyglot only on a §6 ecosystem trigger.** Otherwise the work belongs in Convex actions or the Next.js app.
4. **No paid hosting, no paid infra unless explicitly approved.** Self-hosting is the default. The managed services this rulebook names (Convex Cloud, WorkOS, Resend, Paddle) are the approved exceptions.
5. **Latest stable on scaffold.** Use the latest stable release of every named library/framework. Major floors pinned in the templates are minimums; go newer if a newer stable is out. Verify current stable at write time before recording version floors: context7 if it is configured, else the registry (`npm view <pkg> version`, `go list -m -versions`, PyPI). Canaries/RCs only when depending on a specific unreleased feature.

### §3, §4, §5 — Default stacks

The picks live in the `02-tech-stack.md` templates, which are their single source:

- **§3 — App stack** (framework, language, UI, state, forms, tooling): `app-convex/02-tech-stack.md`. The other TypeScript archetypes carry the §3 picks that apply to them in their own `02-tech-stack.md`.
- **§4 — Convex opt-out** (PostgreSQL, Drizzle, Valkey, rate limiting, WorkOS JWTs in non-TS services): `app-postgres/02-tech-stack.md`.
- **§5 — Content sites** (Astro, islands, where forms post): `content/02-tech-stack.md`.

### §6 — Specialist services

Add a specialist service only on one of these triggers:

- **Python-only library required:** Whisper, Scrapy + Playwright (anti-bot), pdfplumber/camelot/unstructured, Polars-heavy transforms, PaddleOCR/EasyOCR, spaCy, sentence-transformers (local).
- **Go-only ecosystem required:** specific blockchain SDK, CLI being wrapped as a service.
- **CPU-bound work expected to exceed Convex action limits** (~10 min wall time, memory ceilings).
- **High-throughput sustained connections** at volumes Convex is not designed for (mass WebSocket fan-out, SSE at scale), up to the §10 ceiling of 10k concurrent connections per service; past that it is a red flag.

"Call OpenAI/Anthropic/Replicate/Deepgram/ElevenLabs" is not a trigger. It is a Convex action in TypeScript.

**Language, once a trigger has fired:** Python only for the Python-only library trigger. Otherwise Go, including when the service just calls external APIs. Rust only for an on-chain program whose chain requires it; no template covers it, so say that and ask.

**Small Bun server.** When the product needs only a small backend of its own, pick one Bun process with SQLite instead of Convex or Go. All of these must hold: a handful of endpoints, no realtime UI, data that fits one SQLite file on one instance, and a client that is not a web app built on this rulebook (browser extension, desktop app, CLI) or no client at all. It runs on Coolify, deployed through the `deploy-via-manager` skill from the project's own Dockerfile. A web app with a backend stays on Convex.

Go, Python and Bun picks: `service/02-tech-stack.md`. Integration patterns with the calling app: `service/05-system-architecture.md`.

### §7 — Search ladder

1. Convex built-in search (when on Convex): prefix, full-text on a field
2. Postgres FTS + `pg_trgm` (when on Postgres): when search is secondary
3. Meilisearch: typo tolerance, faceted filtering, dedicated search UX
4. Typesense: when Meilisearch limits hit

Never suggest Elasticsearch, OpenSearch or Sonic.

### §8 — Vector search ladder

1. Convex vector search (when on Convex)
2. Postgres + pgvector (when on Postgres)
3. Qdrant: when scale or filtering exceeds the above

### §9 — Background jobs ladder

1. Convex scheduled functions / actions (when on Convex)
2. Go worker polling a Convex `jobs` table: when Convex action limits hit but the job is straightforward
3. trigger.dev: when fan-out orchestration, retries-with-state, or many heterogeneous jobs are needed. On Postgres this is the first tier.
4. BullMQ + Valkey: when trigger.dev features are insufficient

### §10 — Red flags (stop and ask)

If any of these apply, do not force-fit the stack. Name the issue and ask before proceeding:

- Strong multi-region requirements
- Regulated data residency (HIPAA, regional GDPR enforcement, financial regs)
- Real-time at massive scale (>10k concurrent persistent connections per service)
- On-prem deployment requirements
- Heavy analytical / OLAP workload as core feature
- Strong multi-tenant SQL with row-level security as core requirement
- Languages or runtimes not covered here (Elixir, Rust beyond blockchain, JVM)
- GPU-required ML inference at production volume → use Replicate / Modal / Deepgram, or escalate
- Long-running streaming work (multi-hour ML batches, video encoding pipelines)

### §11 — Payments

- **Default:** Paddle (Merchant of Record; handles tax globally).
- **Stripe:** only when the user explicitly approves and has a tax solution. Never propose it as default until Stripe ships MoR.

### §12 — Email

Transactional: Resend. Do not propose Postmark, SES, or self-hosted email unless asked.

### §13 — Repo structure

- App + marketing → two repos, shared design-system package.
- Specialist services → separate repos or a monorepo subpackage. Default to separate repos until 2+ services exist.
- Monorepo tooling, when introduced: Bun workspaces + Turborepo. Do not introduce it until a second package actually exists.

### §14 — Hard anti-patterns (never propose; only an explicit user override lifts one, per §15)

| Category | Never suggest | Use instead |
|---|---|---|
| Hosting | Vercel, Netlify (paid hosting) | Self-hosted |
| Payments | Stripe (until MoR) | Paddle |
| LLM frameworks | LangChain, LangChain.js, LlamaIndex | Build RAG manually first |
| ORM (TS) | Prisma | Drizzle |
| ORM (Go) | GORM | sqlc |
| HTTP frameworks (Go) | Gin, Echo, Fiber | Chi or stdlib `net/http` |
| HTTP frameworks (Node/Bun) | Express | `Bun.serve`; Hono when routing outgrows it |
| Desktop shell | Electron | Tauri |
| Cache/queue | Redis | Valkey |
| Tooling | ESLint + Prettier | Biome |
| Tooling | Husky | Lefthook, installed as below |
| Tooling | Webpack | Vite / Bun build |
| Project structure | Marketing + app in one Next.js project | Two repos |
| ML at production volume on CPU-only | Self-hosted Whisper, Llama, etc. | Replicate / Modal / Deepgram |
| Self-hosted observability | Sentry, PostHog | SaaS free tiers or skip |

**Lefthook install recipe** (single source; copy it into the Lefthook row of the generated `02-tech-stack.md`, escaping `||` as `\|\|` inside the table):

- Root `postinstall: "GIT_CONFIG_GLOBAL=/dev/null lefthook install || true"`, because plain `lefthook install` refuses under a global `core.hooksPath`.
- `no_auto_install: true` in `lefthook.yml`.
- Never `lefthook install -f`, and never list `lefthook` in Bun `trustedDependencies`: its own postinstall runs `lefthook install -f`, overwriting a global `core.hooksPath`.

### §15 — Agent posture

- **Clear-fit project:** auto-classify, propose the stack, proceed unless the user objects.
- **Ambiguous classification:** ask exactly one question, then proceed.
- **§10 red flag fires:** stop, name the issue, ask before proceeding.
- **User overrides a default or a §14 ban:** comply without re-arguing. Note the override but do not block on it.

### §16 — Out of scope

Mobile stacks, analytics, error tracking. If a project needs them, ask the user; do not pick a default.

## Generating the docs

Fill every template in the archetype's folder and write it to `{project-root}/docs/`, keeping the numeric prefix.

- The pre-filled tables in `02-tech-stack.md` are the chosen stack. Do not blank them. Adjust only on a §10 red flag or user override, and record the override and its reason in the file.
- **Multi-platform** (e.g. webapp + mobile): write the component-architecture and ui-flows docs once per platform, keeping the number and adding the platform as a suffix (`06-component-architecture-webapp.md`, `06-component-architecture-mobile.md`). Add a section per platform to `02-tech-stack.md` if the stacks differ.
- Roadmap phases are end-to-end vertical slices, parallel unless a dependency is noted. The feature list is a flat inventory with priority; sequencing belongs in the roadmap. Diagrams are mermaid inside the markdown.

Done when every template has its doc and none still contains a `<!-- guidance -->` comment, an instruction to the writer, or a § number. The project's readers do not have this rulebook: keep the reason a § citation carries, and write "house default" where the number was the whole reason.
