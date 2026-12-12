# frozen_string_literal: true

module Admin
  # How often quick-add got it right over the last DAYS days: overall, and by what read the
  # sentence (rules only, rules + AI, form fallback, statement import).
  class QuickAddAccuracy
    DAYS = 7

    Row = Struct.new(:source, :kept, :answered, :attempts, keyword_init: true) do
      def rate = answered.zero? ? nil : (kept * 100.0 / answered).round
    end

    def initialize(now: Time.current)
      @counts = QuickEntryAttempt.where(created_at: (now - DAYS.days)..now).group(:source, :outcome).count
    end

    def overall = row(nil, @counts)

    # Readers that saw at least one attempt, in QuickEntryAttempt::SOURCES order.
    def by_source
      QuickEntryAttempt::SOURCES.map { |source| row(source, @counts.select { |(s, _), _| s == source }) }
                                .reject { _1.attempts.zero? }
    end

    private

    def row(source, counts)
      by_outcome = counts.each_with_object(Hash.new(0)) { |((_, outcome), n), acc| acc[outcome] += n }
      Row.new(source: source, kept: by_outcome["kept"], attempts: by_outcome.values.sum,
              answered: by_outcome.values.sum - by_outcome["pending"])
    end
  end
end
