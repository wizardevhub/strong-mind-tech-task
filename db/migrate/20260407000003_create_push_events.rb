class CreatePushEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :push_events do |t|
      t.string :github_event_id, null: false
      t.bigint :repository_id, null: false
      t.bigint :push_id, null: false
      t.string :ref, null: false
      t.string :head, null: false
      t.string :before, null: false
      t.string :actor_api_url, null: false
      t.string :repository_api_url, null: false
      t.datetime :event_created_at, null: false
      t.datetime :ingested_at, null: false
      t.jsonb :raw_payload, null: false, default: {}
      t.references :github_user, foreign_key: true
      t.references :github_repository, foreign_key: true

      t.timestamps
    end

    add_index :push_events, :github_event_id, unique: true
    add_index :push_events, [:repository_id, :push_id], unique: true
    add_index :push_events, :ref
    add_index :push_events, :event_created_at
  end
end
