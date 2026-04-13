namespace :github do
  desc "Ingest push events from GitHub public events API"
  task ingest_push_events: :environment do
    summary = Github::PushEventsIngestor.new.call
    puts({ event: "ingest_task_complete", summary: summary }.to_json)
  end
end
