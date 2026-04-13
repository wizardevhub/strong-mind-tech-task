class CreateGithubUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :github_users do |t|
      t.bigint :github_id, null: false
      t.string :login, null: false
      t.string :api_url, null: false
      t.string :avatar_url
      t.jsonb :payload, null: false, default: {}
      t.datetime :fetched_at, null: false

      t.timestamps
    end

    add_index :github_users, :github_id, unique: true
    add_index :github_users, :login
  end
end
