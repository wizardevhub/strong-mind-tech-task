require "test_helper"

class RateLimitPolicyTest < ActiveSupport::TestCase
  test "returns nil when enough remaining budget" do
    response = { "x-ratelimit-remaining" => "10", "x-ratelimit-reset" => (Time.now.to_i + 500).to_s }

    assert_nil Github::RateLimitPolicy.backoff_seconds(response)
  end

  test "returns reset-based backoff when close to limit" do
    response = { "x-ratelimit-remaining" => "1", "x-ratelimit-reset" => (Time.now.to_i + 30).to_s }

    assert_operator Github::RateLimitPolicy.backoff_seconds(response), :>=, 1
  end
end
