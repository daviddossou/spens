# frozen_string_literal: true

module Admin
  module Users
    # Become this user. Refused for admin targets (an admin must never silently wear another
    # admin's hat). Stopping goes through the top-level ImpersonationsController#destroy.
    class ImpersonationsController < BaseController
      def create
        return back_to_user(alert: t("admin.impersonation.refused_admin")) if @user.admin?

        impersonate!(@user)
        record_admin_action("impersonate_start", target: @user)
        redirect_to root_path, notice: t("admin.impersonation.started", name: @user.email)
      end
    end
  end
end
