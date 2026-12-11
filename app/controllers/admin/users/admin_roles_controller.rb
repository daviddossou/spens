# frozen_string_literal: true

module Admin
  module Users
    class AdminRolesController < BaseController
      def create
        @user.update!(admin: true)
        record_admin_action("grant_admin", target: @user)
        back_to_user(notice: t("admin.users.granted"))
      end

      def destroy
        return back_to_user(alert: t("admin.users.cannot_revoke_self")) if @user == current_user

        @user.update!(admin: false)
        record_admin_action("revoke_admin", target: @user)
        back_to_user(notice: t("admin.users.revoked"))
      end
    end
  end
end
