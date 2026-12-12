# frozen_string_literal: true

module Admin
  module Corrections
    # Teaching from a correction: attaches the phrase to a category (alias) or a kind
    # (keyword), active straight away, and marks the correction reviewed.
    class LessonsController < BaseController
      def create
        attempt = QuickEntryAttempt.find(params[:correction_id])
        row = taught_row
        return redirect_to admin_corrections_path, alert: t("admin.corrections.invalid") unless row

        record_admin_action("teach_correction", target: row, metadata: { attempt_id: attempt.id })
        attempt.mark_reviewed!
        redirect_to admin_corrections_path, notice: t("admin.corrections.taught", phrase: row.phrase)
      end

      private

      def taught_row
        phrase = params[:phrase].to_s.strip
        return nil if phrase.blank?

        if params[:taxonomy_key].present?
          return nil unless TransactionTaxonomy.exists?(params[:taxonomy_key])

          LearnedAlias.admin_teach(phrase: phrase, taxonomy_key: params[:taxonomy_key])
        elsif params[:kind].present?
          return nil unless LearnedKeyword::KINDS.include?(params[:kind])

          LearnedKeyword.admin_teach(phrase: phrase, kind: params[:kind])
        end
      end
    end
  end
end
