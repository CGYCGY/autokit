---
name: api-testing
description: Calls a project's REST API through the `api-call` CLI, which handles login, token refresh and auth headers. Use when the user wants an endpoint of their own API tested or called.
---

# API Testing

`api-call` is not on PyPI, so never run bare `uvx api-call`: it fails today, and would run a stranger's package if someone claimed the name. Run it from its private repo (needs the user's GitHub access), in the project root, because config is read from the current directory:

```bash
api() { uvx -q --from 'git+https://github.com/CGYCGY/claude-autokit#subdirectory=packages/api-call' api-call "$@"; }   # redefine in each shell call
api get /users -r -q "page=1&limit=10"
api post /users -d '{"name":"John"}' -r     # or -f body.json; put is the same
api delete /users/1 -y -r                   # without -y it asks, and aborts when there is no terminal
```

Commands: `status`, `login`, `refresh`, `get`, `post`, `put`, `delete`. There is no `patch`; use curl for that. Paths start with `/` and are appended to `BASE_URL`.

- Pass `-r` when you need the body: without it the JSON is drawn in a 500-column box and long values wrap.
- `-r` prints the body only. For the exact status code or response headers, leave `-r` off and add `-H`; with `-r`, `-H` has no effect.
- Even with `-r`, a `GET /users` line comes first, so strip it before piping to `jq`.
- `--no-auth` skips auth for one request.
- A 4xx/5xx prints the error body, then `Error: 1`, and exits 1.

## Config

`.claude/api-testing/.env` in the project. The first run creates it with a `.gitignore`, prints "Please edit .claude/api-testing/.env" and exits 0 without sending the request. Fill it from the project's own config, asking the user for credentials, then rerun.

| `AUTH_MODE` | Needs | Login |
|---|---|---|
| `jwt` (default) | `API_TEST_EMAIL`, `API_TEST_PASSWORD`; optional `AUTH_LOGIN_ENDPOINT` (`/auth/login`), `AUTH_REFRESH_ENDPOINT` (`/auth/refresh`) | `login` once, or `login -e <email> -p <password>` to act as another user |
| `api-key` | `API_KEY`; optional `API_KEY_HEADER` (`X-API-Key`; `Authorization` also works, with the full value in `API_KEY`) | none |
| `basic` | `BASIC_AUTH_USERNAME`, `BASIC_AUTH_PASSWORD` | none |
| `none` | — | none |

- The generated file sets `BASE_URL=http://localhost:3000/api/v1`; if the key is absent the default is `http://localhost/api/v1`. A variable already set in the shell overrides the file.
- `jwt` login posts `{"email", "password"}` and needs both an access and a refresh token in the JSON reply (top level or under `data`). An API that differs, such as cookie sessions, needs another mode or curl.
- Tokens are stored beside the config and refreshed when their recorded expiry passes. On a 401 before that, run `refresh --force`; if the refresh fails, `login` again.
