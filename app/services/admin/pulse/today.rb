# frozen_string_literal: true

module Admin
  module Pulse
    # Today so far, each figure next to its average over the previous days at the same hour.
    class Today
      Metric = Struct.new(:key, :value, :average, :percent, keyword_init: true)

      DAYS = 7

      def initialize(users:, now: Time.current)
        @user_ids = users.select(:id)
        @users = users
        @now = now
      end

      def call
        [
          count_metric(:active_people) { |w| ActivityEvent.by_people.where(user_id: @user_ids, occurred_at: w).distinct.count(:user_id) },
          count_metric(:sign_ups) { |w| @users.where(created_at: w).count },
          count_metric(:transactions) { |w| real_transactions.where(created_at: w).count },
          kept_rate,
          count_metric(:statement_imports) { |w| StatementImport.where(user_id: @user_ids, created_at: w).count }
        ]
      end

      private

      # [start of that day .. same clock time], for today (0) and each previous day.
      def window(days_ago)
        at = @now - days_ago.days
        at.beginning_of_day..at
      end

      def count_metric(key)
        past = (1..DAYS).map { |d| yield window(d) }
        Metric.new(key: key, value: yield(window(0)), average: (past.sum.to_f / DAYS).round(1))
      end

      # Share of answered quick-adds kept as parsed; the average pools the past days.
      def kept_rate
        today = kept_and_answered(window(0))
        past = (1..DAYS).map { |d| kept_and_answered(window(d)) }.transpose.map(&:sum)
        Metric.new(key: :quick_add_kept, value: percent(*today), average: percent(*past), percent: true)
      end

      def kept_and_answered(range)
        outcomes = QuickEntryAttempt.where(user_id: @user_ids, created_at: range).where.not(outcome: "pending")
                                    .group(:outcome).count
        [ outcomes["kept"].to_i, outcomes.values.sum ]
      end

      def percent(kept, answered)
        answered.zero? ? nil : (kept * 100.0 / answered).round
      end

      def real_transactions
        Transaction.where(user_id: @user_ids).joins(:transaction_type)
                   .where.not(transaction_types: { kind: "initial_balance" })
      end
    end
  end
end
