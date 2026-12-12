# frozen_string_literal: true

module Admin
  # A user's way through Spens, step by step: [[step, reached_at | true | nil], ...]. `true`
  # means reached at an unknown time (onboarding finished before it was tracked).
  class UserProgress
    MILESTONES = %w[first_account first_transaction first_goal first_saving budget_complete month_2].freeze

    def initialize(user)
      @user = user
    end

    def call
      milestones = @user.activation_milestones.pluck(:name, :created_at).to_h
      [
        [ "signed_up", @user.created_at ],
        [ "confirmed", @user.confirmed_at ],
        [ "onboarded", onboarded_at ],
        *MILESTONES.map { |name| [ name, milestones[name] ] }
      ]
    end

    private

    def onboarded_at
      return nil unless @user.owned_spaces.exists?(onboarding_current_step: "onboarding_completed")

      @user.activity_events.where(name: "onboarding_completed").minimum(:occurred_at) || true
    end
  end
end
