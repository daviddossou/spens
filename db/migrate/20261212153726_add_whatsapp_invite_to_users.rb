class AddWhatsappInviteToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :whatsapp_invite_state, :string, null: false, default: "pending"
    add_column :users, :whatsapp_invites_shown, :integer, null: false, default: 0
    add_column :users, :whatsapp_invite_last_shown_at, :datetime
  end
end
