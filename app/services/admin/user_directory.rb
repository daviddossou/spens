# frozen_string_literal: true

module Admin
  # The admin user list: one filter at a time, a free-text search, most recently active
  # first. Internal accounts only show under their own filter.
  class UserDirectory
    FILTERS = %w[active_today new_this_week stuck_in_onboarding no_transaction gone_quiet internal].freeze
    NEW_FOR = 7.days

    attr_reader :filter

    def initialize(filter: nil, query: nil, now: Time.current)
      @filter = filter.presence_in(FILTERS)
      @query = query.to_s.strip
      @now = now
    end

    def users
      searched(filtered(@filter)).order(Arel.sql("users.last_active_at DESC NULLS LAST, users.created_at DESC"))
    end

    # { nil => everyone, "active_today" => n, ... }, search applied.
    def counts
      [ nil, *FILTERS ].index_with { |key| searched(filtered(key)).count }
    end

    private

    def filtered(key)
      case key
      when "internal" then User.where(internal: true)
      when "active_today" then external.where(id: active_today)
      when "new_this_week" then external.where(created_at: (@now - NEW_FOR)..@now)
      when "stuck_in_onboarding", "no_transaction", "gone_quiet" then follow_ups.public_send(key)
      else external
      end
    end

    def external = User.external
    def follow_ups = Pulse::FollowUps.new(users: external, now: @now)
    def active_today = ActivityEvent.by_people.where(occurred_at: @now.beginning_of_day..@now).select(:user_id)

    def searched(scope)
      return scope if @query.blank?

      like = "%#{ActiveRecord::Base.sanitize_sql_like(@query)}%"
      scope.where("users.email ILIKE :q OR users.phone_number ILIKE :q OR " \
                  "CONCAT_WS(' ', users.first_name, users.last_name) ILIKE :q", q: like)
    end
  end
end
