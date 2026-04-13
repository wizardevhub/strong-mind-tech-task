module Api
  module V1
    class StatsController < ApplicationController
      def show
        render json: {
          push_events: PushEvent.count,
          github_users: GithubUser.count,
          github_repositories: GithubRepository.count,
          last_ingested_at: PushEvent.maximum(:ingested_at)
        }
      end
    end
  end
end
