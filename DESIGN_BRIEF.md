# Design Brief

## Problem Understanding

The objective is to convert GitHub public events into durable, queryable records for internal analysis of repository and contributor behavior. The source endpoint is a high-churn feed (`/events`), so reliability is achieved by idempotent persistence, explicit rate-limit handling, and observability.

## Proposed Architecture

- `ingest` process calls `https://api.github.com/events`
- Filters to `PushEvent` records only
- Persists raw payload + required structured attributes in PostgreSQL
- Enriches each stored push with actor and repository API data
- Exposes lightweight read endpoints for reviewer verification (`/api/v1/stats`, `/api/v1/push_events`)

Core components:
- `Github::PushEventsIngestor`
- `Github::HttpClient`
- `Github::RateLimitPolicy`
- `Github::Enricher`

## Data Modeling

`push_events`
- durable event store
- raw payload (`raw_payload` JSONB)
- queryable columns: `repository_id`, `push_id`, `ref`, `head`, `before`
- event identifiers and timestamps

`github_users`
- enriched actor metadata from actor URL

`github_repositories`
- enriched repository metadata from repository URL

Tradeoff: keep both normalized enrichment tables and embedded raw event payload for auditability and query performance.

## Rate Limits and Durability

- No authentication token is used.
- **`/events` requests:** Non-JSON bodies no longer crash the cycle before rate-limit handling; `403` triggers logged backoff using `Retry-After` / `X-RateLimit-Reset` when present.
- **Successful `200` responses are always processed** (push rows persisted); we no longer discard a valid payload solely because `remaining` is low on that response.
- **Fan-out control:** Each cycle builds an enrichment budget of `min(x-ratelimit-remaining, MAX_ENRICHMENT_REQUESTS_PER_CYCLE)` so one pass cannot spam dozens of actor/repo API calls beyond the remaining quota cap.
- **Enrichment requests:** On `403`, the enricher sleeps with the same backoff policy and skips that fetch; invalid JSON or non-200 responses are logged and skipped without failing the whole run.
- Retries for the top-level ingest loop remain bounded with incremental wait.
- Unique constraints provide idempotency and safe reruns.
- All accepted push events are persisted durably in PostgreSQL.

## Failure Handling and Operability

- Structured logs are emitted for cycle start/completion, retry events, enrichment success/cache hits, malformed records, and rate-limit backoff.
- Malformed events are isolated per-record and do not crash the entire ingestion cycle.
- Transient failures retry; persistent failures surface with clear logs.

## Tradeoffs and Assumptions

- `/events` is treated as a sliding window, not a historical API.
- Ingestion runs as a **continuous Compose service** (`ingest`) on a fixed poll interval, with an optional **one-off** target (`ingest_once`) for ad-hoc runs and reviewer-style commands.
- Enrichment freshness uses TTL to reduce unnecessary API fan-out while still allowing periodic refresh.

## Intentionally Not Built

- UI/dashboarding layer
- complex background queue workers
- full historical backfill guarantees
- object storage pipeline for avatars/raw offloading
