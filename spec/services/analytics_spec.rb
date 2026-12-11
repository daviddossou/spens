# frozen_string_literal: true

require "rails_helper"

RSpec.describe Analytics do
  let(:user) { create(:user) }
  let(:space) { user.spaces.first }
  let(:client) { instance_double(PostHog::Client, capture: true, group_identify: true) }

  before do
    allow(described_class).to receive(:client).and_return(client)
    Analytics::Context.reset
  end

  after { Analytics::Context.reset }

  it "merges the request context into the event and sets the space group" do
    Analytics::Context.platform = "native"
    Analytics::Context.locale = "fr"
    Analytics::Context.space_id = space.id

    described_class.track(user, "transaction_created", source: "manual")

    expect(client).to have_received(:capture).with(
      uuid: kind_of(String), distinct_id: "user_#{user.id}", event: "transaction_created",
      properties: { platform: "native", locale: "fr", space_id: space.id, source: "manual" },
      groups: { space: space.id }
    )
  end

  describe "local copy" do
    it "keeps the event in activity_events under the uuid PostHog gets" do
      Analytics::Context.platform = "native"
      Analytics::Context.space_id = space.id

      described_class.track(user, "transaction_created", source: "manual")

      event = ActivityEvent.sole
      expect(client).to have_received(:capture).with(hash_including(uuid: event.id))
      expect(event).to have_attributes(user: user, name: "transaction_created", origin: "live",
                                       space_id: space.id, platform: "native",
                                       properties: { "source" => "manual" })
    end

    it "keeps it even when PostHog is not configured" do
      allow(described_class).to receive(:client).and_return(nil)

      described_class.track(user, "transaction_created")

      expect(ActivityEvent.where(user: user, name: "transaction_created")).to exist
    end

    it "dates a backdated event at its own time" do
      at = 3.days.ago.change(usec: 0)

      described_class.track_at(at, user, "activation_first_goal")

      expect(ActivityEvent.sole.occurred_at).to eq(at)
    end

    it "keeps a replayed backfill event once" do
      2.times { described_class.track_once("k", 1.day.ago, user, "onboarding_goal_chosen", goal: "save") }

      expect(ActivityEvent.where(name: "onboarding_goal_chosen").count).to eq(1)
    end

    it "keeps anonymous events without a user" do
      described_class.track_anonymous("turnstile_failed", reason: "timeout")

      expect(ActivityEvent.sole).to have_attributes(user_id: nil, name: "turnstile_failed")
    end

    it "keeps page views locally only" do
      described_class.record_page_view(user, path: "/budgets/:id", page: "budgets#show")

      expect(ActivityEvent.sole).to have_attributes(name: "page_viewed",
                                                    properties: { "path" => "/budgets/:id", "page" => "budgets#show" })
      expect(client).not_to have_received(:capture)
    end

    it "skips a user whose account was just deleted" do
      user.destroy

      described_class.track(user, "users/profile#destroy")

      expect(ActivityEvent.count).to eq(0)
      expect(client).to have_received(:capture)
    end

    it "reports a failed local write and still sends the event to PostHog" do
      allow(ActivityEvent).to receive(:insert).and_raise(ActiveRecord::StatementInvalid, "boom")
      allow(Rails.error).to receive(:report)

      described_class.track(user, "transaction_created")

      expect(Rails.error).to have_received(:report).with(kind_of(ActiveRecord::StatementInvalid), hash_including(handled: true))
      expect(client).to have_received(:capture)
    end
  end

  it "sends no group outside a space" do
    described_class.track(user, "user_signed_in")

    expect(client).to have_received(:capture).with(hash_excluding(:groups))
  end

  it "tracks a resolved quick-entry attempt with its outcome and corrected fields, scoped to its space" do
    attempt = create(:quick_entry_attempt, user: user, space: space, outcome: "edited",
                     corrections: { "amount" => { "from" => 1, "to" => 2 } })

    described_class.track_quick_entry_resolved(attempt)

    expect(client).to have_received(:capture).with(
      hash_including(event: "quick_entry_resolved", groups: { space: space.id },
                     properties: hash_including(outcome: "edited", source: "rules", corrected_fields: [ "amount" ]))
    )
  end

  it "sends nothing while muted" do
    Analytics::Context.muted = true

    described_class.track(user, "transaction_created")
    described_class.record_page_view(user, path: "/", page: "dashboard#show")

    expect(client).not_to have_received(:capture)
    expect(ActivityEvent.count).to eq(0)
  end

  it "backdates an event given a timestamp" do
    at = 2.days.ago

    described_class.track_at(at, user, "activation_first_goal")

    expect(client).to have_received(:capture).with(hash_including(timestamp: at))
  end

  it "never raises when the client fails" do
    allow(client).to receive(:capture).and_raise(StandardError, "down")

    expect { described_class.track(user, "x") }.not_to raise_error
  end

  describe ".amount_bracket" do
    it "bands amounts in 1-2-5 steps per decade" do
      expect([ nil, 0, 7, 12, 1_500, 150_000, 499_999.99, 2_000_000 ].map { |a| described_class.amount_bracket(a) })
        .to eq([ nil, "0", "5-10", "10-20", "1k-2k", "100k-200k", "200k-500k", "2M-5M" ])
    end
  end
end
