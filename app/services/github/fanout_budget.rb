module Github
  # Limits outbound GitHub API calls per ingestion cycle (fan-out control).
  class FanoutBudget
    def initialize(max_requests)
      @remaining = max_requests.nil? ? nil : [max_requests.to_i, 0].max
    end

    def unlimited?
      @remaining.nil?
    end

    def allow_request?
      unlimited? || @remaining.positive?
    end

    # Returns true if a slot was reserved for an outbound HTTP call.
    def consume!
      return true if unlimited?

      return false unless @remaining.positive?

      @remaining -= 1
      true
    end

    def remaining
      unlimited? ? nil : @remaining
    end
  end
end
