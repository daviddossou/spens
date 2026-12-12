# == Schema Information
#
# Table name: user_sessions
#
#  id           :uuid             not null, primary key
#  last_seen_at :datetime         not null, indexed
#  created_at   :datetime         not null
#  updated_at   :datetime         not null
#  user_id      :uuid             not null, indexed
#
# Indexes
#
#  index_user_sessions_on_last_seen_at  (last_seen_at)
#  index_user_sessions_on_user_id       (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (user_id => users.id) ON DELETE => cascade
#
# One row per sign-in. The session cookie only carries its id, so signing out
# revokes the cookie for good, even a copy that a late response writes back.
class UserSession < ApplicationRecord
  WARDEN_KEY = "user_session_id"
  # Same idle lifetime as the session cookie (config/initializers/session_store.rb).
  IDLE_TIMEOUT = 30.days
  SEEN_INTERVAL = 1.hour

  belongs_to :user

  scope :active, -> { where(last_seen_at: IDLE_TIMEOUT.ago..) }
  scope :expired, -> { where(last_seen_at: ...IDLE_TIMEOUT.ago) }

  def self.start(user)
    create!(user: user, last_seen_at: Time.current)
  end

  def seen!
    touch(:last_seen_at) if last_seen_at < SEEN_INTERVAL.ago
  end
end
