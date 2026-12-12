# frozen_string_literal: true

module Admin
  module CategoryGaps
    # Points a category people invented at an existing taxonomy node, as a global alias
    # (active immediately), so the next person gets the suggestion.
    class MappingsController < BaseController
      def create
        phrase = params[:phrase].to_s.strip
        if phrase.blank? || !TransactionTaxonomy.exists?(params[:taxonomy_key])
          return redirect_to admin_category_gaps_path, alert: t("admin.dict.invalid")
        end

        row = LearnedAlias.admin_teach(phrase: phrase, taxonomy_key: params[:taxonomy_key])
        record_admin_action("map_category_gap", target: row, metadata: { taxonomy_key: params[:taxonomy_key] })
        redirect_to admin_category_gaps_path,
                    notice: t("admin.gaps.mapped", phrase: phrase, category: TransactionTaxonomy.name(params[:taxonomy_key]))
      end
    end
  end
end
