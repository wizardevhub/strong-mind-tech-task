require "test_helper"

class PushEventsPaginationTest < ActionDispatch::IntegrationTest
  test "returns paginated shape and clamps page" do
    get "/api/v1/push_events", params: { page: 1, per_page: 10 }
    assert_response :success
    json = JSON.parse(response.body)
    assert_equal [], json["items"]
    assert_equal 1, json["page"]
    assert_equal 10, json["per_page"]
    assert_equal 0, json["total_count"]
    assert_equal 1, json["total_pages"]

    PushEvent.create!(
      github_event_id: "e1",
      repository_id: 1,
      push_id: 101,
      ref: "refs/heads/main",
      head: "a" * 40,
      before: "b" * 40,
      actor_api_url: "https://api.github.com/users/u",
      repository_api_url: "https://api.github.com/repos/o/r",
      event_created_at: Time.current,
      ingested_at: Time.current,
      raw_payload: { "id" => "e1" }
    )

    get "/api/v1/push_events", params: { page: 1, per_page: 10 }
    json = JSON.parse(response.body)
    assert_equal 1, json["items"].size
    assert_equal 1, json["total_count"]
    assert_equal 1, json["total_pages"]

    get "/api/v1/push_events", params: { page: 99, per_page: 10 }
    json = JSON.parse(response.body)
    assert_equal 1, json["page"]
    assert_equal 1, json["items"].size
  end
end
