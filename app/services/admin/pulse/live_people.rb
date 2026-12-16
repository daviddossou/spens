# frozen_string_literal: true

module Admin
  module Pulse
    # People with activity in the last WINDOW, each with their latest event, newest first.
    class LivePeople
      WINDOW = 15.minutes

      def initialize(users:, now: Time.current)
        @users = users
        @now = now
      end

      def call
        ActivityEvent.select("DISTINCT ON (activity_events.user_id) activity_events.*")
                     .where(user_id: @users.select(:id), occurred_at: (@now - WINDOW)..@now)
                     .by_people
                     .order(:user_id, occurred_at: :desc)
                     .includes(:user)
                     .sort_by { -_1.occurred_at.to_f }
      end
    end
  end
end
