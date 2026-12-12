# frozen_string_literal: true

module Admin
  # Review queue over the categories users invented (custom transaction_types with no
  # template). Never edits user data: mapping (Admin::CategoryGaps::MappingsController)
  # teaches a global alias so the NEXT user gets a suggestion; promoting opens the
  # new-taxonomy-node form; dismissing (DismissalsController) records a rejected alias so
  # the name stops resurfacing.
  class CategoryGapsController < BaseController
    def index
      @gaps = CategoryGapReport.build
      @tree_count = TaxonomyNode.where(active: true).count
    end
  end
end
