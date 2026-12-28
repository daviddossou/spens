# frozen_string_literal: true

module Admin
  module Pulse
    # How far the people who signed up in the last DAYS days got, step by step.
    class SignupFunnel
      DAYS = 7
      STEPS = %i[signed_up confirmed onboarded first_account first_transaction came_back].freeze

      def initialize(users:, now: Time.current)
        @cohort = users.where(created_at: (now - DAYS.days)..now)
        @zone = ActiveRecord::Base.connection.quote(now.time_zone.tzinfo.name)
      end

      # [[step, count], ...] in funnel order.
      def call
        STEPS.map { |step| [ step, send(step).count ] }
      end

      private

      def signed_up = @cohort
      def confirmed = @cohort.where.not(confirmed_at: nil)

      def onboarded
        @cohort.where(id: Space.where(onboarding_current_step: "onboarding_completed").select(:user_id))
      end

      def first_account = with_milestone("first_account")
      def first_transaction = with_milestone("first_transaction")

      # Active on a later local day than the one they signed up on.
      def came_back
        later = ActivityEvent.where("activity_events.user_id = users.id")
                             .by_people
                             .where("DATE(activity_events.occurred_at AT TIME ZONE 'UTC' AT TIME ZONE #{@zone}) > " \
                                    "DATE(users.created_at AT TIME ZONE 'UTC' AT TIME ZONE #{@zone})")
        @cohort.where(later.arel.exists)
      end

      def with_milestone(name)
        @cohort.where(id: ActivationMilestone.where(name: name).select(:user_id))
      end
    end
  end
end
