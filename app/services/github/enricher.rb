module Github
  class Enricher
    ENRICHMENT_TTL = 6.hours

    def initialize(http_client: Github::HttpClient.new, logger: Rails.logger, budget: nil)
      @http_client = http_client
      @logger = logger
      @budget = budget
    end

    def call(push_event)
      enrich_user(push_event)
      enrich_repository(push_event)
    end

    private

    attr_reader :http_client, :logger, :budget

    def enrich_user(push_event)
      return if push_event.github_user_id.present?

      existing = GithubUser.find_by(api_url: push_event.actor_api_url)
      if existing && existing.fetched_at > ENRICHMENT_TTL.ago
        push_event.update!(github_user: existing)
        logger.info({ event: "enrichment_cache_hit", kind: "actor", api_url: existing.api_url })
        return
      end

      result = fetch_github_resource(push_event.actor_api_url, kind: "actor")
      return unless result

      payload = result
      user = GithubUser.find_or_initialize_by(github_id: payload.fetch("id"))
      user.assign_attributes(
        login: payload.fetch("login"),
        api_url: payload.fetch("url"),
        avatar_url: payload["avatar_url"],
        payload: payload,
        fetched_at: Time.current
      )
      user.save!
      push_event.update!(github_user: user)
      logger.info({ event: "enrichment_success", kind: "actor", github_id: user.github_id })
    end

    def enrich_repository(push_event)
      return if push_event.github_repository_id.present?

      existing = GithubRepository.find_by(api_url: push_event.repository_api_url)
      if existing && existing.fetched_at > ENRICHMENT_TTL.ago
        push_event.update!(github_repository: existing)
        logger.info({ event: "enrichment_cache_hit", kind: "repository", api_url: existing.api_url })
        return
      end

      result = fetch_github_resource(push_event.repository_api_url, kind: "repository")
      return unless result

      payload = result
      repo = GithubRepository.find_or_initialize_by(github_id: payload.fetch("id"))
      repo.assign_attributes(
        full_name: payload.fetch("full_name"),
        api_url: payload.fetch("url"),
        is_private: payload["private"] || false,
        default_branch: payload["default_branch"],
        payload: payload,
        fetched_at: Time.current
      )
      repo.save!
      push_event.update!(github_repository: repo)
      logger.info({ event: "enrichment_success", kind: "repository", github_id: repo.github_id })
    end

    def fetch_github_resource(url, kind:)
      if budget && !budget.consume!
        logger.warn({ event: "enrichment_budget_exhausted", kind:, budget_remaining: budget.remaining })
        return nil
      end

      response, parsed = http_client.get(url)

      if response.code.to_i == 403
        wait_seconds = Github::RateLimitPolicy.backoff_seconds(response) || 60
        logger.warn({ event: "rate_limit_backoff", scope: "enrichment", kind:, wait_seconds:, status: response.code })
        sleep(wait_seconds)
        return nil
      end

      unless response.code.to_i == 200
        logger.warn({ event: "enrichment_http_error", kind:, status: response.code })
        return nil
      end

      unless parsed.is_a?(Hash)
        logger.warn({ event: "enrichment_invalid_json", kind:, message: "expected JSON object" })
        return nil
      end

      parsed
    end
  end
end
