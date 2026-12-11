# frozen_string_literal: true

module Admin
  # Pulse, the admin home: who is here, how today compares, how new people get on, what is
  # happening and whether Spens is healthy. Internal accounts are left out unless asked.
  class DashboardController < BaseController
    def show
      @include_internal = params[:internal] == "1"
      users = @include_internal ? User.all : User.external
      now = Time.current

      @live = Pulse::LivePeople.new(users: users, now: now).call
      @today = Pulse::Today.new(users: users, now: now).call
      @daily_active = Pulse::DailyActive.new(users: users, now: now).call
      @funnel = Pulse::SignupFunnel.new(users: users, now: now).call
      @follow_ups = Pulse::FollowUps.new(users: users, now: now).call
      @feed = Pulse::Feed.new(users: users, filter: params[:feed])
      @health = Pulse::SystemHealth.new(now: now).call
    end
  end
end
