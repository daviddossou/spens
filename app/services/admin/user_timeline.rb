# frozen_string_literal: true

module Admin
  # What a user did, newest first, a page at a time, grouped by local day. Automatic
  # controller#action events and admin page views are left out: they say nothing about the app.
  class UserTimeline
    PAGE = 50
    FILTERS = {
      "money" => %w[transaction_created transaction_updated transaction_deleted quick_entry_resolved
                    statement_import_started statement_import_saved statement_import_undone
                    statement_import_cancelled statement_import_rejected],
      "pages" => %w[page_viewed],
      "messages" => %w[reminder_sent lifecycle_email_sent lifecycle_email_opened lifecycle_email_clicked
                       lifecycle_email_returned]
    }.freeze

    attr_reader :filter

    def initialize(user, filter: nil, before: nil)
      @user = user
      @filter = filter.presence_in(FILTERS.keys)
      @before = Time.zone.parse(before.to_s) if before.present?
    end

    def events
      @events ||= begin
        scope = @user.activity_events.where.not("activity_events.name LIKE '%#%'")
                     .where.not("activity_events.name = 'page_viewed' AND COALESCE(activity_events.properties->>'page', '') LIKE 'admin/%'")
        scope = scope.where(name: FILTERS.fetch(@filter)) if @filter
        scope = scope.where(occurred_at: ...@before) if @before
        scope.recent.limit(PAGE + 1).to_a
      end
    end

    # [[Date, [event, ...]], ...] for this page.
    def days
      events.first(PAGE).group_by { _1.occurred_at.in_time_zone.to_date }.to_a
    end

    # Cursor for the next page, nil on the last one.
    def earlier_before
      events.first(PAGE).last&.occurred_at&.iso8601(6) if events.size > PAGE
    end
  end
end
