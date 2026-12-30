# Tech Stack

Archetype: **Specialist service**. Default language is Go. Python only with a §6 ecosystem trigger. Bun only for the small Bun server of §6.

## Language Decision

Python only when the problem requires a Python-only library (§6 list). Otherwise Go, including when the service just calls external APIs: Python's ecosystem doesn't help there; Go's footprint does.

Record the chosen language and its trigger:

| Language | Trigger |
|---|---|

## Service (Go default)

<!-- Keep if Go was picked. Delete if Python. -->

| Concern | Choice | Reason |
|---|---|---|
| HTTP | Chi or stdlib `net/http` (Go 1.27+) | §6, §14 — never Gin/Echo/Fiber |
| DB (when needed) | sqlc | §6, §14 — never GORM |
| Migrations | goose or atlas | §6 (sqlc handles queries, not migrations) |
| Logging | stdlib `slog` | §6 |
| Validation | struct tags + `go-playground/validator` | §6 |
| Config | env vars + a typed loader | — |
| Testing | stdlib `testing` + `testify/assert` | — |

## Service (Bun — small server, §6)

<!-- Keep if the small Bun server was picked. Delete otherwise. -->

| Concern | Choice | Reason |
|---|---|---|
| Runtime | Bun, one process | §6 |
| HTTP | `Bun.serve`; Hono when routing outgrows it | §14 — never Express |
| Language | TypeScript (`strict: true`, `noUncheckedIndexedAccess: true`) | §3 |
| Database | SQLite via `bun:sqlite`, on a persistent Coolify volume | §6 — one file, one instance |
| Backup | Litestream to object storage, when losing the data matters | — |
| Validation | Zod | §3 |
| Testing | `bun test` | — |
| Deploy | Own Dockerfile with `EXPOSE` and `HEALTHCHECK`, shipped by `deploy-via-manager` to Coolify | §6 |

## Service (Python — only on §6 trigger)

<!-- Keep if Python was picked. Delete if Go. -->

| Concern | Choice | Reason |
|---|---|---|
| Package manager | uv | §6 — always |
| Framework | FastAPI | §6 |
| ORM (when DB needed) | SQLAlchemy | §6 |
| Logging | structlog | §6 |
| Validation | Pydantic models (FastAPI native) | — |
| Testing | pytest | — |

## Cross-cutting

| Concern | Choice | Reason |
|---|---|---|
| Wire format | JSON over HTTP | §6 — no gRPC unless concrete reason |
| Auth (internal) | Shared secret OR JWT validated via JWKS / shared secret | §4, §6 |
| Hosting | Self-hosted | §1 |
