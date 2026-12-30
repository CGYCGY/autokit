---
name: api-testing
description: Calls a project's REST API through the `api-call` CLI, which handles login, token refresh and auth headers. Use when the user wants an endpoint of their own API tested or called.
---

# API Testing

`uvx api-call <command>` — `status`, `login`, `refresh`, `get`, `post`, `put`, `delete`. Paths are relative to `BASE_URL`.

```bash
uvx api-call get /users -r -q "page=1&limit=10"
uvx api-call post /users -d '{"name":"John"}' -r     # or -f body.json
uvx api-call delete /users/1 -y -r                   # -y skips the confirm prompt, which would hang
```

- Pass `-r` on every request: without it the output is formatted for humans and truncated.
- `--no-auth` skips auth for one request; `-H` shows response headers; `-v` shows the request.
- A 4xx/5xx exits 1 with the error body.

## Config

`.claude/api-testing/.env` in the project. The first run creates it from a template and prints "Please edit .claude/api-testing/.env"; fill it from the project's own config, asking the user for credentials, then rerun.

| `AUTH_MODE` | Needs | Login |
|---|---|---|
| `jwt` (default) | `API_TEST_EMAIL`, `API_TEST_PASSWORD`; optional `AUTH_LOGIN_ENDPOINT` (`/auth/login`), `AUTH_REFRESH_ENDPOINT` (`/auth/refresh`) | `uvx api-call login` once; tokens are stored and auto-refreshed. `refresh --force` if a token error persists |
| `api-key` | `API_KEY`; optional `API_KEY_HEADER` (`X-API-Key`) | none |
| `basic` | `BASIC_AUTH_USERNAME`, `BASIC_AUTH_PASSWORD` | none |
| `none` | — | none |

`BASE_URL` defaults to `http://localhost/api/v1`.
