# frozen_string_literal: true

module Admin
  module Pulse
    # A few checks on whether Spens is working, each { key:, value:, ok: }. Failed jobs only
    # exist where Solid Queue runs (production): elsewhere their value is nil.
    class SystemHealth
      Check = Struct.new(:key, :value, :ok, keyword_init: true)

      def initialize(now: Time.current)
        @now = now
      end

      def call
        [ app_errors, failed_jobs, failed_imports, bot_check ]
      end

      private

      # Errors first seen in the last day and not resolved.
      def app_errors
        count = SolidErrors::Error.where(resolved_at: nil, created_at: (@now - 1.day)..@now).count
        Check.new(key: :app_errors, value: count, ok: count.zero?)
      end

      def failed_jobs
        return Check.new(key: :failed_jobs, value: nil, ok: true) unless solid_queue?

        count = SolidQueue::FailedExecution.count
        Check.new(key: :failed_jobs, value: count, ok: count.zero?)
      end

      def failed_imports
        count = StatementImport.where(status: "failed", updated_at: (@now - 7.days)..@now).count
        Check.new(key: :failed_imports, value: count, ok: count.zero?)
      end

      # Sign-ups blocked by the bot check against sign-ups that went through, today. More
      # blocks than sign-ups hints that real people get stopped.
      def bot_check
        today = @now.beginning_of_day..@now
        blocked = ActivityEvent.where(name: "turnstile_failed", occurred_at: today).count
        signed_up = User.where(created_at: today).count
        Check.new(key: :bot_check, value: [ blocked, signed_up ], ok: blocked <= signed_up)
      end

      def solid_queue?
        Rails.application.config.active_job.queue_adapter == :solid_queue
      end
    end
  end
end
