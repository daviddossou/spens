# frozen_string_literal: true

module Admin
  class LearnedKeywordsController < BaseController
    include Reviewable

    private

    def reviewable_model = LearnedKeyword
  end
end
