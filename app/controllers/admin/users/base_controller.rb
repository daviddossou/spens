# frozen_string_literal: true

module Admin
  module Users
    # Base for the resources nested under an admin user (/admin/users/:user_id/...).
    class BaseController < Admin::BaseController
      before_action :set_user

      private

      def set_user
        @user = User.find(params[:user_id])
      end

      def back_to_user(**flash)
        redirect_to admin_user_path(id: @user.id), **flash
      end
    end
  end
end
