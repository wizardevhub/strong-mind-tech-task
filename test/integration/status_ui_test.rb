require "test_helper"

class StatusUiTest < ActionDispatch::IntegrationTest
  test "status page is served" do
    get "/status"
    assert_response :success
    assert_includes response.body, "GitHub push ingest"
  end
end
