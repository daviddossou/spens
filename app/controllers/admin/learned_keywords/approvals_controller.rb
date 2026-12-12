# frozen_string_literal: true

module Admin
  module LearnedKeywords
    class ApprovalsController < BaseController
      include VocabularyDecision

      vocabulary LearnedKeyword, audit: "keyword"

      def create = approve_record
    end
  end
end
