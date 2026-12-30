# System Architecture

## Service Shape

| Attribute | Value |
|---|---|
| Binary / image | |
| Concurrency model | (goroutines / async / process pool) |
| Persistent state? | Yes / No |
| External dependencies | (other APIs, models on disk, etc.) |

## Architecture Diagram

```mermaid
flowchart LR
  Caller[Convex action / Next.js server] -- HTTP/JSON --> Service
  Service -- callback (optional) --> Convex[Convex HTTP action]
```

## Integration Pattern with Prime Stack

Pick one (§6):

| Pattern | When to use |
|---|---|
| Sync HTTP from Convex action | Work < 30s |
| Async job + callback (Convex enqueues, service processes, service POSTs to Convex HTTP action) | Work > 30s |
| Direct from client with the user's WorkOS JWT, validated against the JWKS endpoint | When bandwidth matters (large file upload to service) |
| Direct from client, the service being the product's only backend | Small Bun server (§6); it keeps its own accounts and session tokens |

Chosen pattern: __

## Endpoints (summary; full contract in 06)

| Endpoint | Method | Purpose |
|---|---|---|
| /healthz | GET | Liveness |
| | | |

## Authentication

Internal calls authenticated via shared secret OR a WorkOS-issued JWT validated against WorkOS's JWKS endpoint. Do not call the WorkOS Management API from this service on the hot path — pass the JWT from the caller and validate.

## Environments

| Environment | Deployment notes |
|---|---|
| Development | Local |
| Staging | |
| Production | |

## Observability

| Concern | Choice |
|---|---|
| Logging | slog (Go) / structlog (Python) — JSON to stdout |
| Metrics | (skip until justified per §1) |
| Tracing | (skip until justified per §1) |
