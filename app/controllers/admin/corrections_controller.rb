# frozen_string_literal: true

module Admin
  # Every edited quick-entry attempt (original phrase → parser guess → user's correction), with
  # the teach form prefilled from the extractor's residual phrase and any mined candidate.
  # Teaching and dismissing live in Admin::Corrections::*.
  class CorrectionsController < BaseController
    include CorrectionHints

    STATES = %w[pending reviewed].freeze

    def index
      @state = params[:state].presence_in(STATES) || "pending"
      scope = @state == "pending" ? QuickEntryAttempt.needs_review : QuickEntryAttempt.reviewed
      @attempts = paginate(scope.includes(:user, :space).order(created_at: :desc))
      @hints = @attempts.index_with { |attempt| hint_for(attempt) }
      @accuracy = QuickAddAccuracy.new.overall
      @active_phrases = LearnedAlias.global.active.count + LearnedKeyword.global.active.count
    end
  end
end
