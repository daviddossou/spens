# frozen_string_literal: true

module Admin
  # Whether Spens works, over a period: errors, background jobs, statement imports, the
  # messages it sends, the bot check and the quick-add parser. Each check carries its
  # figures and whether it needs a look. Browser errors are read from PostHog when it is set up.
  class SystemChecks
    PERIODS = { "24h" => 1.day, "7d" => 7.days, "30d" => 30.days }.freeze

    Check = Struct.new(:key, :ok, :figures, keyword_init: true)

    attr_reader :period, :browser_errors

    def initialize(period: nil, now: Time.current)
      @period = period.presence_in(PERIODS.keys) || "24h"
      @now = now
      @window = (now - PERIODS.fetch(@period))..now
      @browser_errors = BrowserErrors.new(window: @window, now: now) if BrowserErrors.configured?
    end

    def call
      [ app_errors, error_alerts, browser_errors_check, background_jobs, statement_imports, reminders,
        lifecycle_emails, bot_check, quick_add ]
    end

    # Unresolved errors seen in the period, with their occurrences in it.
    def recent_errors(limit: 10)
      occurrences = SolidErrors::Occurrence.where(created_at: @window)
      counts = occurrences.group(:error_id).count
      last_seen = occurrences.group(:error_id).maximum(:created_at)
      SolidErrors::Error.where(id: counts.keys, resolved_at: nil).to_a
                        .sort_by { -last_seen[_1.id].to_f }.first(limit)
                        .map { |error| [ error, counts[error.id], last_seen[error.id] ] }
    end

    def recent_imports(limit: 10)
      StatementImport.where(created_at: @window).includes(:user).with_attached_captures
                     .order(created_at: :desc).limit(limit)
    end

    private

    def app_errors
      fresh = SolidErrors::Error.where(resolved_at: nil, created_at: @window).count
      occurrences = SolidErrors::Occurrence.where(created_at: @window).count
      Check.new(key: :app_errors, ok: fresh.zero?, figures: { new: fresh, occurrences: occurrences })
    end

    # Tracked outside e-mail, so a broken SMTP still shows here.
    def error_alerts
      counts = events(%w[error_alert_sent error_alert_failed]).group(:name).count
      failed = counts["error_alert_failed"].to_i
      Check.new(key: :error_alerts, ok: failed.zero?, figures: { failed: failed, sent: counts["error_alert_sent"].to_i })
    end

    def browser_errors_check
      return Check.new(key: :browser_errors, ok: true, figures: nil) unless browser_errors&.available?

      figures = browser_errors.summary
      Check.new(key: :browser_errors, ok: figures[:app].zero?, figures: figures)
    end

    # Only where Solid Queue runs (production); nil elsewhere.
    def background_jobs
      return Check.new(key: :background_jobs, ok: true, figures: nil) unless solid_queue?

      failed = SolidQueue::FailedExecution.count
      Check.new(key: :background_jobs, ok: failed.zero?,
                figures: { failed: failed, waiting: SolidQueue::ReadyExecution.count })
    end

    def statement_imports
      imports = StatementImport.where(created_at: @window)
      failed = imports.where(status: "failed").count
      Check.new(key: :statement_imports, ok: failed.zero?,
                figures: { started: imports.count, saved: imports.where(status: "saved").count, failed: failed })
    end

    def reminders
      channels = events("reminder_sent").group(Arel.sql("activity_events.properties->>'channel'")).count
      Check.new(key: :reminders, ok: true,
                figures: { sent: channels.values.sum, push: channels["push"].to_i, email: channels["email"].to_i })
    end

    def lifecycle_emails
      counts = events(%w[lifecycle_email_sent lifecycle_email_opened lifecycle_email_clicked]).group(:name).count
      Check.new(key: :lifecycle_emails, ok: true,
                figures: { sent: counts["lifecycle_email_sent"].to_i, opened: counts["lifecycle_email_opened"].to_i,
                           clicked: counts["lifecycle_email_clicked"].to_i })
    end

    # More sign-ups blocked than let through hints that real people get stopped.
    def bot_check
      blocked = events("turnstile_failed").count
      signed_up = User.where(created_at: @window).count
      Check.new(key: :bot_check, ok: blocked <= signed_up, figures: { blocked: blocked, signed_up: signed_up })
    end

    def quick_add
      outcomes = QuickEntryAttempt.where(created_at: @window).group(:outcome).count
      answered = outcomes.except("pending").values.sum
      kept = outcomes["kept"].to_i
      Check.new(key: :quick_add, ok: true,
                figures: { attempts: outcomes.values.sum, kept_rate: answered.zero? ? nil : (kept * 100.0 / answered).round,
                           edited: outcomes["edited"].to_i, deleted: outcomes["deleted"].to_i })
    end

    def events(names) = ActivityEvent.where(name: names, occurred_at: @window)

    def solid_queue?
      Rails.application.config.active_job.queue_adapter == :solid_queue
    end
  end
end
