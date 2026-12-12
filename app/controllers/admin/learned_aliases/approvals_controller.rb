# frozen_string_literal: true

module Admin
  module LearnedAliases
    class ApprovalsController < BaseController
      include VocabularyDecision

      vocabulary LearnedAlias, audit: "alias"

      def create = approve_record
    end
  end
end
