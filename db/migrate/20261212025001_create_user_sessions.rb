class CreateUserSessions < ActiveRecord::Migration[8.1]
  def change
    create_table :user_sessions, id: :uuid do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }, type: :uuid
      t.datetime :last_seen_at, null: false

      t.timestamps
    end
    add_index :user_sessions, :last_seen_at
  end
end
