require "test_helper"

class StatsEndpointTest < ActionDispatch::IntegrationTest
  test "shows ingestion stats" do
    get "/api/v1/stats"

    assert_response :success
    json = JSON.parse(response.body)
    assert json.key?("push_events")
    assert json.key?("github_users")
    assert json.key?("github_repositories")
  end
end
