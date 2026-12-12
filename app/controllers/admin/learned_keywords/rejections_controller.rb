# frozen_string_literal: true

module Admin
  module LearnedKeywords
    # A rejection; destroying it restores the row (the inline Undo).
    class RejectionsController < BaseController
      include VocabularyDecision

      vocabulary LearnedKeyword, audit: "keyword"

      def create = reject_record
      def destroy = restore_record
    end
  end
end
