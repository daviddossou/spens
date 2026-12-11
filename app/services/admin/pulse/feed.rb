# frozen_string_literal: true

module Admin
  module Pulse
    # The latest things people did, newest first. Page views, automatic controller#action
    # events and messages Spens sent are left out: they would drown the rest.
    class Feed
      LIMIT = 25
      HIDDEN = %w[page_viewed reminder_sent lifecycle_email_sent].freeze
      FILTERS = {
        "sign_ups" => %w[user_signed_up email_confirmed onboarding_completed invitation_accepted],
        "money" => %w[transaction_created transaction_updated transaction_deleted quick_entry_resolved
                      statement_import_saved statement_import_undone],
        "problems" => %w[onboarding_step_failed statement_import_rejected turnstile_failed account_deleted]
      }.freeze

      def initialize(users:, filter: nil)
        @users = users
        @filter = filter.presence_in(FILTERS.keys)
      end

      attr_reader :filter

      def call
        scope = ActivityEvent.where(user_id: @users.select(:id)).or(ActivityEvent.where(user_id: nil))
        scope = scope.where.not(name: HIDDEN).where.not("activity_events.name LIKE '%#%'")
        scope = filtered(scope) if @filter
        scope.includes(:user).recent.limit(LIMIT)
      end

      private

      def filtered(scope)
        names = FILTERS.fetch(@filter)
        return scope.where(name: names).or(scope.where("activity_events.name LIKE 'activation\\_%'")) if @filter == "sign_ups"

        scope.where(name: names)
      end
    end
  end
end
