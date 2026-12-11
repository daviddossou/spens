# frozen_string_literal: true

require "rails_helper"

RSpec.describe ActivityEvents::PosthogImport do
  let(:user) { create(:user) }
  let(:space) { user.spaces.first }
  let(:until_time) { Time.utc(2026, 12, 11, 21) }
  let(:queries) { [] }
  let(:page_views) { [] }
  let(:server_events) { [] }
  let(:query) do
    double(:query).tap do |fake|
      allow(fake).to receive(:rows) do |sql|
        queries << sql
        sql.include?("$pageview") ? page_views.shift.to_a : server_events.shift.to_a
      end
    end
  end

  def run = described_class.call(query: query, until_time: until_time)

  def uuid = SecureRandom.uuid

  it "imports a signed-in page view as its page" do
    page_views << [ [ id = uuid, "user_#{user.id}", "2026-09-01T10:00:00.123000Z", "/fr/dashboard" ] ]

    expect(run).to eq(1)

    expect(ActivityEvent.find(id)).to have_attributes(
      user: user, name: "page_viewed", origin: "posthog", occurred_at: Time.utc(2026, 9, 1, 10, 0, 0.123r),
      properties: { "path" => "/dashboard", "page" => "home#show" }
    )
  end

  it "imports a server event without PostHog's own properties" do
    props = { "$geoip_city_name" => "Helsinki", "$lib" => "posthog-ruby", "source" => "quick_add",
              "space_id" => space.id, "platform" => "native", "locale" => "fr" }
    server_events << [ [ id = uuid, "user_#{user.id}", "2026-09-02T08:00:00Z", "transaction_created", props.to_json ] ]

    run

    expect(ActivityEvent.find(id)).to have_attributes(
      name: "transaction_created", space_id: space.id, platform: "native",
      properties: { "source" => "quick_add", "locale" => "fr" }
    )
  end

  it "keeps anonymous events and skips deleted users and debug ids" do
    server_events << [
      [ anonymous = uuid, "anonymous", "2026-09-03T08:00:00Z", "turnstile_failed", "{}" ],
      [ uuid, "user_#{SecureRandom.uuid}", "2026-09-03T08:01:00Z", "transaction_created", "{}" ],
      [ uuid, "debug_verify", "2026-09-03T08:02:00Z", "deploy_verification", "{}" ]
    ]

    run

    expect(ActivityEvent.pluck(:id)).to eq([ anonymous ])
  end

  it "adds nothing when run again" do
    row = [ uuid, "user_#{user.id}", "2026-09-01T10:00:00Z", "/fr/dashboard" ]
    page_views << [ row ] << [ row ]

    run
    expect(run).to eq(0)
    expect(ActivityEvent.count).to eq(1)
  end

  it "stops at the given time and pages on from the last timestamp" do
    stub_const("#{described_class}::BATCH", 2)
    page_views << [
      [ uuid, "user_#{user.id}", "2026-09-01T10:00:00Z", "/fr/dashboard" ],
      [ uuid, "user_#{user.id}", "2026-09-01T11:00:00Z", "/fr/budgets" ]
    ] << [ [ uuid, "user_#{user.id}", "2026-09-01T12:00:00Z", "/fr/goals" ] ]

    run

    expect(ActivityEvent.count).to eq(3)
    page_queries = queries.select { |sql| sql.include?("$pageview") }
    expect(page_queries.last).to include("timestamp >= toDateTime64('2026-09-01 11:00:00.000000', 6, 'UTC')")
    expect(page_queries).to all(include("timestamp < toDateTime64('2026-12-11 21:00:00.000000', 6, 'UTC')"))
  end

  it "stops where local recording started when no time is given" do
    create(:activity_event, occurred_at: Time.utc(2026, 12, 12, 9))

    described_class.call(query: query)

    expect(queries).to all(include("timestamp < toDateTime64('2026-12-12 09:00:00.000000', 6, 'UTC')"))
  end
end
