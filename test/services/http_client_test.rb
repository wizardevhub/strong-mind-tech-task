require "test_helper"

class HttpClientTest < ActiveSupport::TestCase
  test "parse_json_body returns nil for invalid JSON without raising" do
    client = Github::HttpClient.new
    assert_nil client.send(:parse_json_body, "not json {")
  end
end
