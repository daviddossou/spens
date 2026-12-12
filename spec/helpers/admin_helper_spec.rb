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
end
