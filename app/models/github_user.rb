class GithubUser < ApplicationRecord
  has_many :push_events, dependent: :nullify

  validates :github_id, :login, :api_url, :fetched_at, presence: true
  validates :github_id, uniqueness: true
end
