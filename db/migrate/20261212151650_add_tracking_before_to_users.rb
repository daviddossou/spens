class AddTrackingBeforeToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :tracking_before, :string
    add_column :users, :tracking_stop_reason, :string
  end
end
