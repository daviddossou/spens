# frozen_string_literal: true

require "rails_helper"

RSpec.describe ActivityEvents::PagePath do
  describe ".call" do
    it "drops the locale, the query string and every id" do
      expect(described_class.call("/fr/budgets/3f2c9a1e-1b2c-4d5e-8f90-123456789abc?month=2")).to eq("/budgets/:id")
      expect(described_class.call("/en/budget_items/42/entries")).to eq("/budget_items/:id/entries")
    end

    it "keeps the root as /" do
      expect([ "/fr", "/", nil ].map { |path| described_class.call(path) }).to eq([ "/", "/", "/" ])
    end
  end

  describe ".page" do
    it "names the controller and action a path routes to" do
      expect(described_class.page("/fr/dashboard")).to eq("home#show")
    end

    it "is nil for a path that routes nowhere" do
      expect(described_class.page("/fr/no-such-page")).to be_nil
    end
  end
end
