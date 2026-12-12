# frozen_string_literal: true

module Admin
  module Corrections
    # Nothing to teach from this correction: mark it reviewed.
    class DismissalsController < BaseController
      def create
        attempt = QuickEntryAttempt.find(params[:correction_id])
        attempt.mark_reviewed!
        record_admin_action("dismiss_correction", target: attempt)
        redirect_to admin_corrections_path, notice: t("admin.corrections.dismissed")
      end
    end
  end
end
