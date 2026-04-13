class PushEvent < ApplicationRecord
  belongs_to :github_user, optional: true
  belongs_to :github_repository, optional: true

  validates :github_event_id, :repository_id, :push_id, :ref, :head, :before,
            :actor_api_url, :repository_api_url, :event_created_at, :ingested_at,
            :raw_payload, presence: true

  validates :github_event_id, uniqueness: true
  validates :push_id, uniqueness: { scope: :repository_id }
end
