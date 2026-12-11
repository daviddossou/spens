class CreateActivityEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :activity_events, id: :uuid, default: nil do |t|
      t.references :user, type: :uuid, foreign_key: true, index: false
      t.uuid :space_id
      t.string :name, null: false
      t.jsonb :properties, null: false, default: {}
      t.string :platform
      t.string :origin, null: false, default: "live"
      t.datetime :occurred_at, null: false
      t.datetime :created_at, null: false
    end

    add_index :activity_events, %i[user_id occurred_at]
    add_index :activity_events, %i[name occurred_at]
    add_index :activity_events, :occurred_at
  end
end
