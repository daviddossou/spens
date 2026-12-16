# frozen_string_literal: true

module Admin
  # Where each user is and how they use Spens, loaded for a whole page of users at once:
  # stage, active days over the last DAYS days, platforms over the last month, last activity.
  class UserSnapshot
    DAYS = 14
    STAGES = %w[onboarding no_transaction activated habit].freeze

    Entry = Struct.new(:stage, :active_days, :platforms, :last_seen_at, keyword_init: true)

    # { user_id => Entry }
    def self.for(users, now: Time.current) = new(users, now).call

    def initialize(users, now)
      @ids = users.map(&:id)
      @now = now
      @zone = ActiveRecord::Base.connection.quote(now.time_zone.tzinfo.name)
    end

    def call
      milestones = ActivationMilestone.where(user_id: @ids).pluck(:user_id, :name)
                                      .group_by(&:first).transform_values { |rows| rows.map(&:last) }
      onboarded = Space.where(user_id: @ids, onboarding_current_step: "onboarding_completed").distinct.pluck(:user_id)
      days = active_days
      platforms = recent_platforms
      last_seen = ActivityEvent.by_people.where(user_id: @ids).group(:user_id).maximum(:occurred_at)

      @ids.index_with do |id|
        Entry.new(stage: stage(milestones.fetch(id, []), onboarded.include?(id)),
                  active_days: days.fetch(id, []), platforms: platforms.fetch(id, []), last_seen_at: last_seen[id])
      end
    end

    # The local days of the window, oldest first.
    def self.window(now) = ((now.to_date - (DAYS - 1))..now.to_date).to_a

    private

    def stage(milestones, onboarded)
      if milestones.include?("month_2") then "habit"
      elsif milestones.include?("first_transaction") then "activated"
      elsif onboarded then "no_transaction"
      else "onboarding"
      end
    end

    def active_days
      first_day = @now.to_date - (DAYS - 1)
      ActivityEvent.where(user_id: @ids, occurred_at: first_day.beginning_of_day..@now)
                   .by_people
                   .distinct
                   .pluck(:user_id, Arel.sql("DATE(activity_events.occurred_at AT TIME ZONE 'UTC' AT TIME ZONE #{@zone})"))
                   .group_by(&:first).transform_values { |rows| rows.map(&:last) }
    end

    def recent_platforms
      ActivityEvent.where(user_id: @ids, occurred_at: (@now - 30.days)..@now).where.not(platform: nil)
                   .by_people
                   .distinct.pluck(:user_id, :platform)
                   .group_by(&:first).transform_values { |rows| rows.map(&:last).sort }
    end
  end
end
