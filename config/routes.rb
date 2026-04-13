Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check
  get "status", to: "ui#status"

  namespace :api do
    namespace :v1 do
      get "stats", to: "stats#show"
      get "push_events", to: "push_events#index"
    end
  end
end
