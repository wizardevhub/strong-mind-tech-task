module Github
  class PushEventsIngestor
    EVENTS_URL = "https://api.github.com/events".freeze
    MAX_RETRIES = 3

    def initialize(http_client: Github::HttpClient.new, logger: Rails.logger)
      @http_client = http_client
      @logger = logger
    end

    def call
      with_retries do
        logger.info({ event: "ingest_cycle_start", source: EVENTS_URL })
        response, payload = http_client.get(EVENTS_URL)

        if response.code.to_i == 403
          wait_seconds = Github::RateLimitPolicy.backoff_seconds(response) || 60
          logger.warn({ event: "rate_limit_backoff", scope: "events", wait_seconds:, status: response.code })
          sleep(wait_seconds)
          return empty_summary
        end

        unless response.code.to_i == 200
          logger.error({
            event: "events_request_failed",
            status: response.code,
            body_preview: response.body.to_s.byteslice(0, 240)
          })
          return empty_summary
        end

        unless payload.is_a?(Array)
          logger.error({ event: "events_invalid_json", message: "expected JSON array from /events" })
          return empty_summary
        end

        remaining_header = response["x-ratelimit-remaining"].to_i
        max_cap = ENV.fetch("MAX_ENRICHMENT_REQUESTS_PER_CYCLE", "40").to_i
        # Header reflects quota after this /events call; cap fan-out so one cycle cannot exhaust the hour.
        budget_limit = [remaining_header, max_cap].min
        budget = Github::FanoutBudget.new(budget_limit)
        enricher = Github::Enricher.new(http_client: http_client, logger: logger, budget: budget)

        logger.info({
          event: "ingest_rate_limit_context",
          x_ratelimit_remaining: remaining_header,
          enrichment_budget: budget_limit
        })

        process_payload(payload, enricher)
      end
    end

    private

    attr_reader :http_client, :logger

    def empty_summary
      { fetched: 0, push_events: 0, inserted: 0, duplicates: 0, malformed: 0 }
    end

    def process_payload(payload, enricher)
      events = payload
      push_events = events.select { |event| event["type"] == "PushEvent" }

      inserted = 0
      duplicates = 0
      malformed = 0

      push_events.each do |event|
        begin
          parsed = parse_push_event(event)
          record = PushEvent.find_or_initialize_by(github_event_id: parsed[:github_event_id])
          is_new = record.new_record?
          record.assign_attributes(parsed)
          record.save!
          inserted += 1 if is_new
          duplicates += 1 unless is_new
          enricher.call(record)
        rescue StandardError => e
          malformed += 1
          logger.error({ event: "push_event_processing_failed", message: e.message, github_event_id: event["id"] })
        end
      end

      summary = {
        fetched: events.size,
        push_events: push_events.size,
        inserted:,
        duplicates:,
        malformed:
      }
      logger.info(summary.merge(event: "ingest_cycle_complete"))
      summary
    end

    def parse_push_event(event)
      payload = event.fetch("payload")
      actor = event.fetch("actor")
      repo = event.fetch("repo")

      {
        github_event_id: event.fetch("id"),
        repository_id: payload.fetch("repository_id"),
        push_id: payload.fetch("push_id"),
        ref: payload.fetch("ref"),
        head: payload.fetch("head"),
        before: payload.fetch("before"),
        actor_api_url: actor.fetch("url"),
        repository_api_url: repo.fetch("url"),
        event_created_at: Time.iso8601(event.fetch("created_at")),
        ingested_at: Time.current,
        raw_payload: event
      }
    end

    def with_retries
      attempts = 0
      begin
        attempts += 1
        yield
      rescue StandardError => e
        if attempts < MAX_RETRIES
          wait_seconds = attempts**2
          logger.warn({ event: "ingest_retry", attempt: attempts, wait_seconds:, message: e.message })
          sleep(wait_seconds)
          retry
        end

        logger.error({ event: "ingest_failed", attempts:, message: e.message })
        raise
      end
    end
  end
end
