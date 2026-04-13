module Github
  class RateLimitPolicy
    MIN_REMAINING = 2

    def self.backoff_seconds(response)
      return nil unless response

      remaining = response["x-ratelimit-remaining"].to_i
      reset_at = response["x-ratelimit-reset"].to_i
      retry_after = response["retry-after"]&.to_i

      return retry_after if retry_after&.positive?
      return nil if remaining > MIN_REMAINING

      [reset_at - Time.now.to_i, 1].max
    end
  end
end
