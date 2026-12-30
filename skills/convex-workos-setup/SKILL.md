---
name: convex-workos-setup
description: Connects a project to the owner's shared WorkOS account and their Convex team - creates the Convex project and its dev and production deployments, registers the WorkOS redirect and webhook, and fills the env on both sides. Use when a project needs its Convex or WorkOS set up, when one is missing a redirect, webhook or env var, or to link this skill's vault config.
argument-hint: "[link | doctor | dev | prod]"
allowed-tools: Bash, Read
---

# Convex + WorkOS setup

One WorkOS account serves every app, so one sign-up works everywhere; each app has its own Convex project in one team. Only the Convex project, redirect and webhook are per app.

Run from the project root with `bun ${CLAUDE_SKILL_DIR}/tools/setup.ts <command>`:

| Command | Does |
|---|---|
| `link` | symlinks the vault config to this skill's `.env`; run once after `/library use` |
| `doctor` | checks the config, both API keys, which of Apple and Google are on, and the Convex login; changes nothing |
| `compare <file>...` | says which env files hold the shared WorkOS values, by name only |
| `run --env dev\|prod ...` | shows the plan; add `--apply` to carry it out |

`run` options:

- `--project <slug>`: Convex project to create. Needed only while the Convex directory has no `.env.local`.
- `--convex-dir <dir>`: the directory that holds `convex/`. Default `packages/convex`, `packages/backend`, or `.`, whichever has one.
- `--redirect <uri>`: repeatable. The first one goes into the app env file.
- `--app-env <file>` with `--prefix EXPO_PUBLIC_|NEXT_PUBLIC_|VITE_`: writes the Convex URL, client id and redirect. `NEXT_PUBLIC_` also gets the server-side AuthKit values.
- `--webhook-path <path>`: default `/workos/webhook`, the route `@convex-dev/workos-authkit` registers. `--no-webhook` for a backend without one.

"set up convex and workos" = `doctor` (if the config is missing, `link`) → `run --env dev` without `--apply`, read the plan → `--apply` → push the code (`bunx convex dev --once` in the Convex directory; env must exist first, because AuthKit fails the push without it) → the same for `prod`, pushed with `bunx convex deploy` → `run` again for both: every line says `ok`.

- Never read, print or `cat` `.env`, the vault file or `convex env list --include-values`: a value shown in a session is leaked. The tool prints names and states only. To compare keys use `compare`.
- `run` is idempotent and only adds. If a Convex variable already has a different value it stops; `--force` replaces it, and is for a key rotation the user asked for.
- WorkOS environments are shared by live apps. Do not remove or edit another app's redirect or webhook, change the default redirect, or set a JWT template without the user's word: each one affects every app.
- Production is real. Ask before the first `--env prod --apply` or `convex deploy` of a project unless the user already asked for production.

## What sharing WorkOS means for the app's code

- Every app's webhook receives the users of all apps. Do not create the app's own user row on `user.created`; create it when the person first opens the app.
- Someone who signed up through another app earlier never triggers `user.created` here, and access tokens carry no email unless the environment has a JWT template. On first sign-in, fetch the person with `authKit.workos.userManagement.getUser(identity.subject)` in an action.
- `user.deleted` means the shared account is gone, for every app.

## Gotchas

- The first push writes `AGENTS.md` and `CLAUDE.md` into the Convex directory unless its `convex.json` has `"aiFiles": { "enabled": false }`.
- Expo reads `.env.local` before `.env.production`, even in a local release build: move it aside or the prod app talks to dev.

## Not automated

Apple and Google connections are set once per WorkOS environment in the dashboard and shared by all apps; staging having one says nothing about production. `bunx convex login` needs the user's browser once per machine.

## Config

The file is `~/.vault/github.com/CGYCGY/autokit/skills/convex-workos-setup/.env` (`VAULT_DIR` overrides `~/.vault`); names are in `.env.example`. If it is absent on a new machine the vault needs cloning and `git-crypt unlock`, which the user does.
