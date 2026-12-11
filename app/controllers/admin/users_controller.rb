# frozen_string_literal: true

module Admin
  # What an admin does to a user lives in Admin::Users::* (impersonation, admin role,
  # internal flag).
  class UsersController < BaseController
    def index
      scope = User.includes(:memberships).order(created_at: :desc)
      scope = scope.where("email ILIKE ?", "%#{ActiveRecord::Base.sanitize_sql_like(params[:q])}%") if params[:q].present?
      @users = paginate(scope)
    end

    def show
      @user = User.find(params[:id])
      @owned_spaces = @user.owned_spaces
      @spaces = @user.spaces.includes(:accounts)
      @recent_transactions = @user.transactions.includes(:transaction_type, :account, :space)
                                  .order(transaction_date: :desc, created_at: :desc).limit(10)
      @debts = @user.debts.order(created_at: :desc).limit(10)
      @attempts = QuickEntryAttempt.where(user: @user).order(created_at: :desc).limit(10)
    end
  end
end
