# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::QuickAddAccuracy do
  let(:user) { create(:user) }

  def attempt(source, outcome, at: 1.day.ago)
    create(:quick_entry_attempt, user: user, space: user.spaces.first, source: source, outcome: outcome, created_at: at)
  end

  it "gives the kept rate of answered attempts, overall and by reader, over the last week" do
    attempt("rules", "kept")
    attempt("rules", "edited")
    attempt("ai", "kept")
    attempt("ai", "pending")
    attempt("rules", "deleted", at: 10.days.ago)

    accuracy = described_class.new

    expect(accuracy.overall).to have_attributes(kept: 2, answered: 3, attempts: 4, rate: 67)
    expect(accuracy.by_source.map { [ _1.source, _1.rate ] }).to eq([ [ "rules", 50 ], [ "ai", 100 ] ])
  end

  it "has no rate without answered attempts" do
    expect(described_class.new.overall.rate).to be_nil
  end
end
