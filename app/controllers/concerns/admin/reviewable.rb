# frozen_string_literal: true

module Admin
  # The review list shared by the two learned-vocabulary screens (aliases and keywords). Each
  # including controller supplies `reviewable_model`; approving and rejecting live in
  # Admin::VocabularyDecision.
  module Reviewable
    extend ActiveSupport::Concern

    STATES = %w[candidate active rejected].freeze

    def index
      @state = params[:state].presence_in(STATES) || "candidate"
      # Global tier only: personal (space-scoped) rows are the user's own vocabulary, managed
      # from the space settings screen — not subject to admin review.
      scope = reviewable_model.global.where(state: @state).order(confirmations: :desc, created_at: :desc)
      if params[:q].present?
        scope = scope.where("phrase ILIKE ?", "%#{ActiveRecord::Base.sanitize_sql_like(params[:q])}%")
      end
      @state_counts = reviewable_state_counts
      @records = paginate(scope)
      # Utterance samples are review context — only worth the scan for candidates.
      @samples = @state == "candidate" ? sample_utterances(@records) : {}
      render "admin/shared/review_list"
    end

    private

    def reviewable_state_counts = reviewable_model.global.group(:state).count


    # Best-effort { record.id => [utterance, ...] }: there's no FK from a learned row back to the
    # attempts that taught it, so we scan a recent window of attempts and keep those whose
    # normalized text contains the candidate phrase. Good enough to give a reviewer context.
    def sample_utterances(records, limit: 3, window: 500)
      return {} if records.empty?

      recent = QuickEntryAttempt.order(created_at: :desc).limit(window).pluck(:text)
                                .map { |text| [ CategoryText.normalize(text), text ] }
      records.each_with_object({}) do |row, acc|
        acc[row.id] = recent.select { |norm, _| norm.include?(row.phrase) }.first(limit).map(&:last)
      end
    end
  end
end
