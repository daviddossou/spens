# frozen_string_literal: true

module Admin
  module Pulse
    # People worth reaching out to, as counts.
    class FollowUps
      RECENT = 30.days
      STUCK_AFTER = 2.days
      QUIET_AFTER = 14.days

      def initialize(users:, now: Time.current)
        @users = users
        @now = now
      end

      def call
        { stuck_in_onboarding: stuck_in_onboarding.count, no_transaction: no_transaction.count,
          gone_quiet: gone_quiet.count }
      end

      # Signed up recently, started more than STUCK_AFTER ago, onboarding not finished.
      def stuck_in_onboarding
        @users.where(created_at: (@now - RECENT)..(@now - STUCK_AFTER))
              .where.not(id: Space.where(onboarding_current_step: "onboarding_completed").select(:user_id))
      end

      # Signed up recently and never added a transaction.
      def no_transaction
        @users.where(created_at: (@now - RECENT)..@now).where.not(id: milestone("first_transaction"))
      end

      # Used the app for real once, nothing for QUIET_AFTER.
      def gone_quiet
        @users.where(id: milestone("first_transaction")).where(last_active_at: ...(@now - QUIET_AFTER))
      end

      private

      def milestone(name) = ActivationMilestone.where(name: name).select(:user_id)
    end
  end
end
