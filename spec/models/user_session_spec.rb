# frozen_string_literal: true

require "rails_helper"

RSpec.describe UserSession, type: :model do
  let(:user) { create(:user) }

  describe ".active / .expired" do
    it "splits sessions on the cookie's idle lifetime" do
      fresh = described_class.create!(user: user, last_seen_at: 29.days.ago)
      stale = described_class.create!(user: user, last_seen_at: 31.days.ago)

      expect(described_class.active).to contain_exactly(fresh)
      expect(described_class.expired).to contain_exactly(stale)
    end
  end

  describe "#seen!" do
    it "leaves a recent last_seen_at alone to spare a write per request" do
      user_session = described_class.create!(user: user, last_seen_at: 10.minutes.ago)

      expect { user_session.seen! }.not_to(change { user_session.reload.last_seen_at })
    end

    it "moves last_seen_at forward once the interval has passed" do
      user_session = described_class.create!(user: user, last_seen_at: 2.hours.ago)

      user_session.seen!

      expect(user_session.reload.last_seen_at).to be_within(1.second).of(Time.current)
    end
  end

  it "goes away with its user" do
    described_class.start(user)

    expect { user.destroy }.to change(described_class, :count).by(-1)
  end
end
