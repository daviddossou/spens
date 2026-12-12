# frozen_string_literal: true

module Admin
  module CategoryGaps
    # Not a real gap: keeps a rejected global alias so the report filters the name out for good.
    class DismissalsController < BaseController
      def create
        phrase = params[:phrase].to_s.strip
        return redirect_to admin_category_gaps_path, alert: t("admin.dict.invalid") if phrase.blank?

        row = LearnedAlias.find_or_initialize_by(phrase: CategoryText.normalize(phrase), space_id: nil)
        row.display_phrase ||= phrase
        row.taxonomy_key = row.taxonomy_key.presence || "uncategorized_expense"
        row.source = row.source.presence || "miner"
        row.state = "rejected"
        row.save!
        record_admin_action("dismiss_category_gap", target: row)
        redirect_to admin_category_gaps_path, notice: t("admin.gaps.dismissed", phrase: phrase)
      end
    end
  end
end
