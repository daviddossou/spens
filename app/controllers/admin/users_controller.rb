# frozen_string_literal: true

module Admin
  # Who uses Spens and how. What an admin does to a user lives in Admin::Users::*
  # (impersonation, admin role, internal flag).
  class UsersController < BaseController
    def index
      @directory = UserDirectory.new(filter: params[:filter], query: params[:q])
      @users = paginate(@directory.users)
      @snapshots = UserSnapshot.for(@users)
    end

    def show
      @user = User.find(params[:id])
      @snapshot = UserSnapshot.for([ @user ]).fetch(@user.id)
      @progress = UserProgress.new(@user).call
      @engagement = UserEngagement.new(@user).call
      @reach = UserReach.new(@user).call
      @spaces = @user.spaces.includes(:memberships, :accounts)
      @timeline = UserTimeline.new(@user, filter: params[:timeline], before: params[:before])
    end
  end
end
