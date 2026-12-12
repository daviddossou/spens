# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::BrowserErrors do
  let(:now) { Time.zone.parse("2026-12-10T15:00:00Z") }
  let(:query) { instance_double(ActivityEvents::PosthogQuery) }
  let(:rows) do
    [
      [ "2026-12-10T14:00:00Z", "TypeError", "Cannot read properties of null (reading 'value')",
        "/fr/transactions/392852df-88f2-40d7-b9d9-5e4ac2e013ea/edit", "person-a", 3 ],
      [ "2026-12-10T13:00:00Z", "TypeError", "Cannot read properties of null (reading 'value')", "/fr/dashboard", "person-b", 1 ],
      [ "2026-12-10T12:00:00Z", "Error", "Script error.", "/guide", "person-c", 7 ],
      [ "2026-12-10T11:00:00Z", "DOMException", "AbortError: signal is aborted without reason", "/dashboard", "person-a", 2 ],
      [ "2026-11-20T11:00:00Z", "TypeError", "Cannot read properties of null (reading 'value')", "/fr/dashboard", "person-d", 5 ]
    ]
  end

  around { |example| travel_to(now) { example.run } }

  before do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    allow(query).to receive(:rows).and_return(rows)
  end

  def errors(window: (now - 1.day)..now) = described_class.new(window: window, now: now, query: query)

  it "counts our own errors and the people they hit in the period, apart from the rest" do
    expect(errors.summary).to eq(app: 4, people: 2, total: 13)
  end

  it "groups by error, ours first, with the page it shows up on most, ids scrubbed" do
    first = errors.groups.first

    expect(errors.groups.map(&:kind)).to eq(%i[app external noise])
    expect(first).to have_attributes(type: "TypeError", occurrences: 4, people: 2,
                                     page: "/fr/transactions/:id/edit", last_seen: Time.zone.parse("2026-12-10T14:00:00Z"))
  end

  it "keeps e-mails, ids and long numbers out of the messages" do
    allow(query).to receive(:rows).and_return(
      [ [ "2026-12-10T14:00:00Z", "Error", "Bad amount 125000 for jane@example.com on /t/392852df-88f2-40d7-b9d9-5e4ac2e013ea?x=1",
          "/budgets", "person-a", 1 ] ]
    )

    expect(errors.groups.first.message).to eq("Bad amount # for [email] on /t/:id")
  end

  it "sorts cross-origin and in-app browser errors apart from cancelled requests" do
    expect(described_class.kind_of("Script error.")).to eq(:external)
    expect(described_class.kind_of("Error invoking postMessage: Java object is gone")).to eq(:external)
    expect(described_class.kind_of("Failed to fetch")).to eq(:noise)
    expect(described_class.kind_of("AbortError: The user aborted a request.")).to eq(:noise)
    expect(described_class.kind_of("Content missing")).to eq(:app)
  end

  it "follows each kind week by week" do
    weeks = errors.trend

    expect(weeks.map(&:starts_on)).to eq([ Date.new(2026, 11, 16), Date.new(2026, 12, 7) ])
    expect(weeks.last).to have_attributes(counts: { app: 4, external: 7, noise: 2 }, people: 3)
  end

  it "reports PostHog failures and shows nothing instead of breaking the page" do
    allow(query).to receive(:rows).and_raise(Net::HTTPError.new("PostHog query 500", nil))
    allow(Rails.error).to receive(:report)

    expect(errors.available?).to be(false)
    expect(Rails.error).to have_received(:report).with(kind_of(Net::HTTPError), hash_including(handled: true))
  end
end
