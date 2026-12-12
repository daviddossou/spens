# frozen_string_literal: true

module Admin
  # How a user used Spens over the last DAYS days: the days they were active, how their
  # transactions came in (quick-add, form, statement import) and how often quick-add got it right.
  class UserEngagement
    DAYS = 30

    Result = Struct.new(:days, :active_days, :by_source, :quick_add_kept, :quick_add_answered, keyword_init: true)

    def initialize(user, now: Time.current)
      @user = user
      @now = now
      @since = (now.to_date - (DAYS - 1)).beginning_of_day
    end

    def call
      kept, answered = quick_add_accuracy
      Result.new(days: ((@now.to_date - (DAYS - 1))..@now.to_date).to_a, active_days: active_days,
                 by_source: by_source, quick_add_kept: kept, quick_add_answered: answered)
    end

    private

    def active_days
      zone = ActiveRecord::Base.connection.quote(@now.time_zone.tzinfo.name)
      @user.activity_events.where(occurred_at: @since..@now).distinct
           .pluck(Arel.sql("DATE(activity_events.occurred_at AT TIME ZONE 'UTC' AT TIME ZONE #{zone})"))
    end

    # { "quick_add" => n, "form" => n, "import" => n }, opening balances left out.
    def by_source
      added = Transaction.where(user_id: @user.id, created_at: @since..@now).joins(:transaction_type)
                         .where.not(transaction_types: { kind: "initial_balance" })
      quick_add = added.where(id: QuickEntryAttempt.where.not(transaction_id: nil).select(:transaction_id)).count
      import = added.where.not(statement_import_id: nil).count
      { "quick_add" => quick_add, "form" => added.count - quick_add - import, "import" => import }
    end

    def quick_add_accuracy
      outcomes = QuickEntryAttempt.where(user_id: @user.id, created_at: @since..@now)
                                  .where.not(outcome: "pending").group(:outcome).count
      [ outcomes["kept"].to_i, outcomes.values.sum ]
    end
  end
end
