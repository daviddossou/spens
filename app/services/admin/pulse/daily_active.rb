# frozen_string_literal: true

module Admin
  module Pulse
    # Distinct active people per local day over the last DAYS days, today included, gaps as 0.
    class DailyActive
      DAYS = 30

      def initialize(users:, now: Time.current)
        @users = users
        @now = now
      end

      # [[Date, count], ...] oldest first.
      def call
        first_day = @now.to_date - (DAYS - 1)
        counts = ActivityEvent.where(user_id: @users.select(:id), occurred_at: first_day.beginning_of_day..@now)
                              .by_people
                              .group(Arel.sql(local_day_sql))
                              .distinct.count(:user_id)
                              .transform_keys(&:to_date)
        (first_day..@now.to_date).map { |day| [ day, counts.fetch(day, 0) ] }
      end

      private

      def local_day_sql
        zone = ActiveRecord::Base.connection.quote(@now.time_zone.tzinfo.name)
        "DATE(activity_events.occurred_at AT TIME ZONE 'UTC' AT TIME ZONE #{zone})"
      end
    end
  end
end
