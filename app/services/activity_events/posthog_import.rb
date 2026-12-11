# frozen_string_literal: true

module ActivityEvents
  # Copies the PostHog history into activity_events so the admin timelines don't start at
  # deploy: the server-side events (sent by posthog-ruby, the ones Analytics now records
  # locally) and signed-in page views, up to when local recording started. Events of
  # deleted users and of debug ids are skipped. Safe to re-run: rows keep PostHog's uuid.
  class PosthogImport
    BATCH = 5_000
    START = Time.utc(2026, 1, 1)
    UUID = /\A[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z/

    PAGE_VIEWS = "SELECT uuid, distinct_id, timestamp, properties.$pathname FROM events " \
                 "WHERE event = '$pageview' AND startsWith(distinct_id, 'user_') AND %<window>s " \
                 "ORDER BY timestamp ASC LIMIT %<limit>d"
    SERVER_EVENTS = "SELECT uuid, distinct_id, timestamp, event, properties FROM events " \
                    "WHERE properties.$lib = 'posthog-ruby' AND NOT startsWith(event, '$') AND %<window>s " \
                    "ORDER BY timestamp ASC LIMIT %<limit>d"

    def self.call(...) = new(...).call

    def initialize(query: PosthogQuery.new, until_time: nil)
      @query = query
      @until = until_time || ActivityEvent.where(origin: "live").minimum(:occurred_at) || Time.current
      @user_ids = User.pluck(:id).to_set
      @pages = {}
    end

    # Number of rows added.
    def call
      before = ActivityEvent.where(origin: "posthog").count
      import(PAGE_VIEWS) { |row| page_view(*row) }
      import(SERVER_EVENTS) { |row| server_event(*row) }
      ActivityEvent.where(origin: "posthog").count - before
    end

    private

    # Pages by timestamp; a batch restarts at the last timestamp seen and the uuid
    # conflict drops the rows read twice.
    def import(sql)
      from = START
      loop do
        rows = @query.rows(format(sql, window: window(from), limit: BATCH))
        records = rows.filter_map { |row| yield row }
        ActivityEvent.insert_all(records) if records.any?
        break if rows.size < BATCH

        last = Time.zone.parse(rows.last[2])
        raise "PostHog import stuck: #{BATCH} events at #{last.iso8601(6)}" if last == from

        from = last
      end
    end

    def page_view(uuid, distinct_id, timestamp, pathname)
      user_id = user_id(distinct_id) or return

      row(uuid, user_id, "page_viewed", timestamp,
          { "path" => PagePath.call(pathname), "page" => page(pathname) })
    end

    def server_event(uuid, distinct_id, timestamp, event, properties)
      user_id = user_id(distinct_id)
      return if user_id.nil? && distinct_id != "anonymous"

      props = JSON.parse(properties.presence || "{}").reject { |key, _| key.start_with?("$") }
      space_id = props["space_id"].to_s.match?(UUID) ? props["space_id"] : nil
      row(uuid, user_id, event, timestamp, props.except("space_id", "platform"),
          space_id: space_id, platform: props["platform"])
    end

    def row(uuid, user_id, name, timestamp, properties, space_id: nil, platform: nil)
      { id: uuid, user_id: user_id, name: name, properties: properties, space_id: space_id,
        platform: platform, origin: "posthog", occurred_at: Time.zone.parse(timestamp) }
    end

    def user_id(distinct_id)
      id = distinct_id.to_s.delete_prefix("user_")
      id if distinct_id.to_s.start_with?("user_") && @user_ids.include?(id)
    end

    def page(pathname)
      @pages.fetch(pathname) { @pages[pathname] = PagePath.page(pathname) }
    end

    def window(from)
      "timestamp >= #{datetime(from)} AND timestamp < #{datetime(@until)}"
    end

    def datetime(time)
      "toDateTime64('#{time.utc.strftime('%Y-%m-%d %H:%M:%S.%6N')}', 6, 'UTC')"
    end
  end
end
