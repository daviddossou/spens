# frozen_string_literal: true

module Admin
  # Browser errors PostHog captured ($exception), grouped by cause for the System page: ours,
  # external (in-app browsers, cross-origin scripts) or noise (a cancelled request, a lost
  # connection). Only counts, scrubbed messages and page shapes come out: no person, no amount.
  class BrowserErrors
    KINDS = %i[app external noise].freeze
    TREND_WEEKS = 8
    EXTERNAL = [ /\AScript error\.?\z/, /Java object is gone/, /Java exception was raised/,
                 /webkit\.messageHandlers/, /xbrowser is not defined/ ].freeze
    NOISE = [ /AbortError/, /\AFailed to fetch\z/, /\ALoad failed\z/, /NetworkError/, /ResizeObserver loop/ ].freeze
    UUID = /\h{8}-\h{4}-\h{4}-\h{4}-\h{12}/

    QUERY = <<~SQL
      select toStartOfHour(timestamp),
             JSONExtractString(JSONExtractArrayRaw(properties.$exception_list)[1], 'type'),
             substring(JSONExtractString(JSONExtractArrayRaw(properties.$exception_list)[1], 'value'), 1, 300),
             properties.$pathname, toString(person_id), count()
      from events
      where event = '$exception' and timestamp >= now() - interval #{TREND_WEEKS * 7} day
      group by 1, 2, 3, 4, 5
      limit 20000
    SQL

    Group = Struct.new(:kind, :type, :message, :occurrences, :people, :page, :last_seen, keyword_init: true)
    Week = Struct.new(:starts_on, :counts, :people, keyword_init: true)
    Row = Struct.new(:at, :type, :message, :page, :person, :count, :kind)

    def self.configured?
      ActivityEvents::PosthogQuery.configured?
    end

    def self.kind_of(message)
      return :external if EXTERNAL.any? { message.match?(_1) }
      return :noise if NOISE.any? { message.match?(_1) }

      :app
    end

    def initialize(window:, now: Time.current, query: nil)
      @window = window
      @now = now
      @query = query
    end

    def available?
      !rows.nil?
    end

    # Figures for the System check: occurrences of our own errors, the people they hit, all errors.
    def summary
      app = in_window.select { _1.kind == :app }
      { app: app.sum(&:count), people: app.map(&:person).uniq.size, total: in_window.sum(&:count) }
    end

    # Ours first: they are the ones to fix.
    def groups(limit: 10)
      in_window.group_by { [ _1.type, _1.message ] }.map do |(type, message), rows|
        Group.new(kind: rows.first.kind, type: type, message: message, occurrences: rows.sum(&:count),
                  people: rows.map(&:person).uniq.size, last_seen: rows.map(&:at).max,
                  page: rows.group_by(&:page).max_by { |_, page_rows| page_rows.sum(&:count) }.first)
      end.sort_by { [ KINDS.index(_1.kind), -_1.occurrences ] }.first(limit)
    end

    def trend
      rows.group_by { _1.at.to_date.beginning_of_week }.sort.last(TREND_WEEKS).map do |starts_on, rows|
        counts = KINDS.index_with { |kind| rows.select { _1.kind == kind }.sum(&:count) }
        Week.new(starts_on: starts_on, counts: counts, people: rows.map(&:person).uniq.size)
      end
    end

    private

    def in_window
      @in_window ||= rows.select { @window.cover?(_1.at) }
    end

    def rows
      return @rows if defined?(@rows)

      @rows = Rails.cache.fetch("admin/browser_errors", expires_in: 10.minutes) { fetch }&.map { build_row(_1) }
    rescue Net::HTTPError, Timeout::Error, SocketError, SystemCallError, OpenSSL::SSL::SSLError, JSON::ParserError => e
      Rails.error.report(e, handled: true, context: { admin: "browser_errors" })
      @rows = nil
    end

    def fetch
      (@query || ActivityEvents::PosthogQuery.new).rows(QUERY)
    end

    def build_row((at, type, message, page, person, count))
      message = scrub(message.to_s)
      Row.new(Time.zone.parse(at.to_s), type.to_s, message, scrub_page(page.to_s), person, count.to_i,
              self.class.kind_of(message))
    end

    def scrub(message)
      message.gsub(UUID, ":id").gsub(/[\w.+-]+@[\w-]+\.[\w.-]+/, "[email]").gsub(/\d{3,}/, "#")
             .gsub(/\?\S*/, "").first(160)
    end

    def scrub_page(page)
      page.gsub(UUID, ":id").gsub(%r{/\d+(?=/|\z)}, "/:n").presence || "—"
    end
  end
end
