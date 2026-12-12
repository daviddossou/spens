# frozen_string_literal: true

module Admin
  # The learning-loop monitor: every quick-add submission, what produced it, and what the user
  # did with it.
  class QuickEntryAttemptsController < BaseController
    def index
      @outcome = params[:outcome].presence_in(QuickEntryAttempt.outcomes.keys)
      @source = params[:source].presence_in(QuickEntryAttempt::SOURCES)
      scope = QuickEntryAttempt.includes(:user, :space, :created_transaction).order(created_at: :desc)
      scope = scope.where(source: @source) if @source
      @outcome_counts = scope.reorder(nil).group(:outcome).count
      scope = scope.where(outcome: @outcome) if @outcome
      @attempts = paginate(scope)
      @accuracy = QuickAddAccuracy.new
    end
  end
end
