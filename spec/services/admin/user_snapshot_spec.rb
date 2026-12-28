# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::UserSnapshot do
  let(:now) { Time.zone.local(2026, 12, 10, 15, 0) }

  around { |example| travel_to(now) { example.run } }

  def snapshot(user) = described_class.for([ user ], now: now).fetch(user.id)

  it "places each user on their way: onboarding, no transaction, activated, habit" do
    onboarding = create(:user, :onboarding_incomplete)
    onboarded = create(:user)
    activated = create(:user).tap { ActivationMilestone.create!(user: _1, name: "first_transaction") }
    habit = create(:user).tap { ActivationMilestone.create!(user: _1, name: "month_2") }

    expect([ onboarding, onboarded, activated, habit ].map { snapshot(_1).stage })
      .to eq(%w[onboarding no_transaction activated habit])
  end

  it "knows the days they were active over the last two weeks, their platforms and last activity" do
    user = create(:user)
    create(:activity_event, user: user, occurred_at: now - 1.hour, platform: "native")
    create(:activity_event, user: user, occurred_at: now - 2.hours, platform: "web")
    create(:activity_event, user: user, occurred_at: 3.days.ago)
    create(:activity_event, user: user, occurred_at: 20.days.ago)

    entry = snapshot(user)

    expect(entry.active_days).to contain_exactly(now.to_date, 3.days.ago.to_date)
    expect(entry.platforms).to eq(%w[native web])
    expect(entry.last_seen_at).to eq(now - 1.hour)
  end

  it "does not take messages Spens sent them for activity" do
    user = create(:user)
    create(:activity_event, user: user, occurred_at: 3.days.ago, platform: "native")
    create(:activity_event, user: user, occurred_at: now - 1.hour, name: "reminder_sent")
    create(:activity_event, user: user, occurred_at: now - 2.hours, name: "lifecycle_email_opened", platform: "web")

    entry = snapshot(user)

    expect(entry.active_days).to eq([ 3.days.ago.to_date ])
    expect(entry.platforms).to eq(%w[native])
    expect(entry.last_seen_at).to eq(3.days.ago)
  end

  it "has a fourteen-day window ending today" do
    expect(described_class.window(now)).to eq(((now.to_date - 13)..now.to_date).to_a)
  end
end
