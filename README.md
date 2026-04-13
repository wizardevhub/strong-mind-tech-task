# GitHub Push Events Ingestion Service

Internal service that ingests public GitHub [`/events`](https://api.github.com/events), keeps only **PushEvent** rows, stores **raw + structured** fields in PostgreSQL, **enriches** actor/repository metadata, and exposes a small **API** plus a **status UI** for checks.

**Design brief (architecture, tradeoffs, rate limits):** see [`DESIGN_BRIEF.md`](DESIGN_BRIEF.md).

## Prerequisites

- [Docker Desktop](https://www.docker.com/products/docker-desktop/) (macOS) with **Docker Compose v2**

## Stack

- Ruby on Rails (API-only)
- PostgreSQL 16
- Docker + Docker Compose

## Architecture (high level)

```text
GitHub GET /events  →  ingest (poll)  →  PostgreSQL (push_events, users, repos)
                              ↘ enrichment (actor/repo URLs, budget + backoff)
web: GET /up, /status, /api/v1/*  ←  same Rails app
```

Detailed ASCII diagram:

```text
                            +------------------------------+
                            |      GitHub Public API       |
                            |   GET /events (mixed types)  |
                            +---------------+--------------+
                                            |
                                            | poll
                                            v
                            +------------------------------+
                            |      ingest service          |
                            | rake github:ingest_push_events
                            | - filter type=PushEvent      |
                            | - parse + validate payload   |
                            | - retry/backoff on failures  |
                            +---------------+--------------+
                                            |
                                            | persist raw + structured fields
                                            v
                    +-----------------------+------------------------+
                    |                    PostgreSQL                  |
                    |------------------------------------------------|
                    | push_events                                    |
                    | github_users / github_repositories             |
                    +-----------------------+------------------------+

      +---------------------------------------------------------------+
      | web (Rails API + status UI)                                   |
      | - GET /up          health (HTML green page = OK)            |
      | - GET /status      dashboard (stats + paginated table)      |
      | - GET /api/v1/stats                                           |
      | - GET /api/v1/push_events?page=&per_page=                     |
      +---------------------------------------------------------------+
```

## Start the system

From the repository root:

```bash
docker compose up --build
```

**Services:**

| Service   | Role |
|-----------|------|
| `db`      | PostgreSQL (data volume `pg_data`) |
| `web`     | Rails API on **http://localhost:3000** |
| `ingest`  | Continuous ingestion (default **60s** between cycles) |

To run **only** database + API (no background ingest):

```bash
docker compose up --build db web
```

## Ingestion

**Continuous (default when you `docker compose up` everything):** already running as `ingest`.

**Start ingest alone** (if you only brought up `db` + `web`):

```bash
docker compose up ingest
```

**One-off cycle** (matches reviewer-style “run ingest once”):

```bash
docker compose run --rm ingest_once
```

**Polling interval** (seconds between cycles):

```bash
INGEST_INTERVAL_SECONDS=120 docker compose up ingest
```

**Enrichment fan-out cap** (per cycle, also bounded by `X-RateLimit-Remaining`):

```bash
MAX_ENRICHMENT_REQUESTS_PER_CYCLE=20 docker compose up ingest
```

## Tests

```bash
docker compose run --rm test
```

The `test` service runs `rails db:prepare` then the test suite. After large code changes, rebuild if needed: `docker compose build test`.

## Status UI

With `web` running, open:

**http://localhost:3000/status**

- Live **stats** (push count, users, repos, last ingested time)
- **Paginated** push table: **Previous / Next**, **per page** (10 / 25 / 50 / 100)
- **Refresh** (current page) and optional **auto-refresh** every 30s

## HTTP API

| Method | Path | Description |
|--------|------|---------------|
| GET | `/up` | Load-balancer style health check; **200** + green HTML body = healthy |
| GET | `/status` | HTML dashboard (same as above) |
| GET | `/api/v1/stats` | JSON aggregate counts + `last_ingested_at` |
| GET | `/api/v1/push_events` | Paginated push rows (see below) |

### `GET /api/v1/push_events`

**Query parameters:**

- `page` — default `1` (out-of-range values are **clamped** to the last page)
- `per_page` — default `25`, max `100`
- `limit` — optional alias for `per_page` (backwards compatibility)

**Response JSON:**

```json
{
  "items": [ /* push event objects */ ],
  "page": 1,
  "per_page": 25,
  "total_count": 123,
  "total_pages": 5
}
```

**Examples:**

```bash
curl -s http://localhost:3000/api/v1/stats | head -c 500
curl -s "http://localhost:3000/api/v1/push_events?page=1&per_page=10"
```

With [jq](https://jqlang.org/):

```bash
curl -s http://localhost:3000/api/v1/stats | jq .
curl -s "http://localhost:3000/api/v1/push_events?page=1&per_page=5" | jq '.items | length, .total_count'
```

## How to verify it’s working

1. **Start stack:** `docker compose up --build`
2. **Confirm ingest** is running (or run `docker compose run --rm ingest_once` once).
3. **Logs:**

   ```bash
   docker compose logs -f web
   docker compose logs -f ingest
   ```

   Look for: `ingest_cycle_start`, `ingest_cycle_complete` (with counts), `enrichment_success` / `enrichment_cache_hit`, and `rate_limit_backoff` if GitHub throttles you.

4. **Database:**

   ```bash
   docker compose exec db psql -U postgres -d github_events_development -c "SELECT COUNT(*) FROM push_events;"
   docker compose exec db psql -U postgres -d github_events_development -c "SELECT github_event_id, repository_id, push_id, ref, head, before FROM push_events ORDER BY event_created_at DESC LIMIT 10;"
   ```

5. **API or UI:**
   - Browser: **http://localhost:3000/status**
   - Or: `curl -s http://localhost:3000/api/v1/stats` and paginated `push_events` as above.

**Timing:** Expect the first ingest **within one poll interval** after `ingest` starts (default **60s**), or **immediately** after a successful `ingest_once` run.

## Notes

- **No GitHub token** — unauthenticated rate limits apply; the app backs off and caps enrichment requests per cycle.
- **Idempotency:** unique constraints on `github_event_id` and `(repository_id, push_id)`; safe to rerun ingest.
- **Raw payload:** `push_events.raw_payload` (JSONB) for audit; structured columns for querying without JSON parsing.
- **Deliverables for reviewers:** runnable Compose stack, [`DESIGN_BRIEF.md`](DESIGN_BRIEF.md), and this README.
