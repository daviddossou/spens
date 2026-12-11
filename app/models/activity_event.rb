# frozen_string_literal: true

# == Schema Information
#
# Table name: activity_events
#
#  id          :uuid             not null, primary key
#  name        :string           not null, indexed => [occurred_at]
#  occurred_at :datetime         not null, indexed, indexed => [name], indexed => [user_id]
#  origin      :string           default("live"), not null
#  platform    :string
#  properties  :jsonb            not null
#  created_at  :datetime         not null
#  space_id    :uuid
#  user_id     :uuid             indexed => [occurred_at]
#
# Indexes
#
#  index_activity_events_on_name_and_occurred_at     (name,occurred_at)
#  index_activity_events_on_occurred_at              (occurred_at)
#  index_activity_events_on_user_id_and_occurred_at  (user_id,occurred_at)
#
# Foreign Keys
#
#  fk_rails_...  (user_id => users.id)
#
# Local copy of the analytics events, read by the admin. The id is the uuid PostHog got for
# the same event, so the history import (origin "posthog") never duplicates a live row.
class ActivityEvent < ApplicationRecord
  ORIGINS = %w[live posthog].freeze

  belongs_to :user, optional: true

  validates :name, :occurred_at, presence: true
  validates :origin, inclusion: { in: ORIGINS }

  scope :recent, -> { order(occurred_at: :desc) }
end
