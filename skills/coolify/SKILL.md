---
name: coolify
description: Operates Coolify through its API outside of a deploy - app logs, env vars, deployment status, domain, resource limits, one-click services, extra apps in a project. Use when the user wants to inspect or change something on Coolify; deploying a project is deploy-via-manager's job.
allowed-tools: Bash, Read, Write, Edit, Glob
---

# Coolify

Tools are in `${CLAUDE_SKILL_DIR}/tools`. Run them from the project root: they read `deploy/.env.deploy` there, which needs `COOLIFY_BASE_URL` and `COOLIFY_API_TOKEN`. The create tools also need `COOLIFY_SERVER_UUID`, and `create-app.sh` needs `COOLIFY_DEST_UUID`. The app's own uuid is `COOLIFY_APP_UUID`.

Quote the token in that file. Coolify tokens look like `<id>|<hash>`, and the file is `source`d, so an unquoted `|` runs as a pipe.

| Tool | Args | Output |
|------|------|--------|
| `list-servers.sh` | none | `uuid\|name\|ip` per line |
| `list-projects.sh` | none | `uuid\|name\|desc` per line |
| `create-project.sh` | `<name>` | uuid |
| `create-app.sh` | `<project-uuid> <app-name> <image> [environment-name]` | uuid; also writes `COOLIFY_APP_UUID` and `COOLIFY_WEBHOOK_URL` to `deploy/.env.deploy`, replacing any app recorded there |
| `create-service.sh` | `<project-uuid> <type> <name> [environment-name]` | service uuid; `type` is the one-click catalog slug, e.g. `cloudflared` |
| `set-envs.sh` | `<app-uuid> <env-file>` | status, never the values |
| `update-app-domain.sh` | `<app-uuid> <fqdn>` | status; include the scheme, `https://app.example.com` |
| `get-deployment-status.sh` | `<app-uuid>` | `queued`, `in_progress`, `finished`, `failed`, or `none` before the first deployment |
| `get-config.sh` | none | the non-secret values in `deploy/.env.deploy` |
| `set-config.sh` | `<key> <value>` | writes one value to `deploy/.env.deploy`, quoted |
| `get-app-logs.sh` | `<app-uuid> [lines]` | raw log lines (default 100); exit 2 if this Coolify has no log API |

- `create-app.sh` and `create-service.sh` deploy immediately unless `INSTANT_DEPLOY=false`. Set it when the image is not pushed yet or env vars must exist before the first start.
- `create-app.sh` also reads these env vars: `DOCKER_IMAGE_TAG` (default `latest`), `EXPOSED_PORT` (overrides `EXPOSE` in `deploy/Dockerfile`; default `80`), `PORTS_MAPPINGS` (`"25:25,587:587"`), `PERSISTENT_STORAGES` (`"vol-name:/data,vol2:/mnt"`). A volume that fails to attach is only a warning on stderr.
- Without an environment name, both create tools use the project's first environment. List the names with `GET /api/v1/projects/<project-uuid>/environments`.
- `set-envs.sh` sends each value verbatim, including surrounding quotes, one `KEY=VALUE` per line. Running containers get the change on the next deploy. Pass the complete file: the bulk route may replace the app's whole env set rather than merge into it.
- `set-envs.sh` and `get-app-logs.sh` work on applications only. For a service use `PATCH /api/v1/services/<uuid>/envs/bulk` with body `{"data":[{"key":"K","value":"V"}]}`, and `GET /api/v1/services/<uuid>/logs?sub_service_name=<compose-service>`.

## Deploying

First deploys and redeploys go through the `deploy-via-manager` skill. The manager scaffolds `deploy/`, creates the app, sets env vars and DNS, and rewrites `deploy/.env.deploy` on every deploy, so anything written there by hand for an app it manages is lost. Use the tools here for what it has no verb for; do not build or push images from this skill.

## Resource limits

```bash
source deploy/.env.deploy
curl -sS --fail-with-body -X PATCH "${COOLIFY_BASE_URL}/api/v1/applications/${COOLIFY_APP_UUID}" \
  -H "Authorization: Bearer ${COOLIFY_API_TOKEN}" -H "Content-Type: application/json" \
  -d '{"limits_cpus":"<cpu>","limits_memory":"<memory>"}'
```

Baselines, to adjust to the workload: static site `0.5` CPU / `256M`; lightweight API `1` / `512M`; heavy API (high traffic, background jobs, LLM calls) `2` / `1G`; worker `1` / `512M` to `1G`.
