# frozen_string_literal: true

module Admin
  module Users
    # Team and test accounts, kept out of the admin metrics.
    class InternalFlagsController < BaseController
      def create
        @user.update!(internal: true)
        record_admin_action("mark_internal", target: @user)
        back_to_user(notice: t("admin.users.marked_internal"))
      end

      def destroy
        @user.update!(internal: false)
        record_admin_action("unmark_internal", target: @user)
        back_to_user(notice: t("admin.users.unmarked_internal"))
      end
    end
  end
end
