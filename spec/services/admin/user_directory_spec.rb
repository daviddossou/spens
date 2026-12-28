# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::UserDirectory do
  let(:now) { Time.zone.local(2026, 12, 10, 15, 0) }

  around { |example| travel_to(now) { example.run } }

  def users(**args) = described_class.new(**args).users.to_a

  it "lists real users, most recently active first, internal ones only under their own filter" do
    older = create(:user, last_active_at: 2.days.ago)
    recent = create(:user, last_active_at: 1.hour.ago)
    never = create(:user, last_active_at: nil)
    staff = create(:user, internal: true)

    expect(users).to eq([ recent, older, never ])
    expect(users(filter: "internal")).to eq([ staff ])
  end

  it "filters on who was active today and who is new this week" do
    today = create(:user, created_at: 30.days.ago)
    create(:activity_event, user: today, occurred_at: 1.hour.ago)
    fresh = create(:user, created_at: 2.days.ago)
    reminded = create(:user, created_at: 30.days.ago)
    create(:activity_event, user: reminded, occurred_at: 1.hour.ago, name: "reminder_sent")

    expect(users(filter: "active_today")).to eq([ today ])
    expect(users(filter: "new_this_week")).to eq([ fresh ])
  end

  it "reuses the Pulse follow-up definitions" do
    stuck = create(:user, :onboarding_incomplete, created_at: 5.days.ago)

    expect(users(filter: "stuck_in_onboarding")).to eq([ stuck ])
  end

  it "searches by full name, e-mail or phone, and counts every filter for that search" do
    awa = create(:user, first_name: "Awa", last_name: "Kouassi", email: "a@example.com")
    create(:user, first_name: "Idriss", phone_number: "+22997000000")

    expect(users(query: "awa kou")).to eq([ awa ])
    expect(users(query: "97000").map(&:first_name)).to eq([ "Idriss" ])
    expect(described_class.new(query: "awa").counts).to include(nil => 1, "new_this_week" => 1, "internal" => 0)
  end

  it "ignores an unknown filter" do
    expect(described_class.new(filter: "everyone; drop").filter).to be_nil
  end
end
