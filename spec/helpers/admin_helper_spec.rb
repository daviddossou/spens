# frozen_string_literal: true

require "rails_helper"

RSpec.describe AdminHelper, type: :helper do
  describe "#admin_time" do
    it "says how long ago a recent time was, in French too" do
      expect(I18n.with_locale(:fr) { helper.admin_time(5.minutes.ago) }).to eq("il y a 5 minutes")
      expect(I18n.with_locale(:fr) { helper.admin_time(20.seconds.ago) }).to eq("il y a moins d'une minute")
      expect(I18n.with_locale(:fr) { helper.admin_time(3.hours.ago) }).to eq("il y a environ 3 heures")
    end

    it "gives the date and time beyond a day" do
      at = Time.zone.local(2026, 9, 12, 10, 41)

      expect(helper.admin_time(at)).to eq("2026-09-12 10:41")
    end
  end

  describe "#admin_parsed_summary" do
    it "says what the parser understood in one line" do
      draft = { "kind" => "debt_out", "transaction_type_name" => "Provisions", "amount" => 15_000.0,
                "transaction_date" => "2026-09-12" }

      expect(helper.admin_parsed_summary(draft)).to eq("Debt (lent) · Provisions · 15,000 · 2026-09-12")
      expect(helper.admin_parsed_summary({})).to eq("—")
    end
  end

  describe "#admin_source_label" do
    it "names where a learned phrase came from, falling back to the raw source" do
      expect(helper.admin_source_label("edit_diff")).to eq("User correction")
      expect(helper.admin_source_label("brand_new")).to eq("Brand new")
    end
  end
end
