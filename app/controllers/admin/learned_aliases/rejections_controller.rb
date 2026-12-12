# frozen_string_literal: true

module Admin
  module LearnedAliases
    # A rejection; destroying it restores the row (the inline Undo).
    class RejectionsController < BaseController
      include VocabularyDecision

      vocabulary LearnedAlias, audit: "alias"

      def create = reject_record
      def destroy = restore_record
    end
  end
end
