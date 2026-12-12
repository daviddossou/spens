# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::AcquisitionSource do
  def source(acquisition) = described_class.call(User.new(acquisition: acquisition))

  it "names the first-touch source and keeps the campaign" do
    expect(source("utm_source" => "whatsapp", "utm_campaign" => "abidjan-nov")).to eq([ "whatsapp", "abidjan-nov" ])
    expect(source("utm_source" => "guide")).to eq([ "guide", nil ])
    expect(source("guide_link" => "pdf")).to eq([ "guide", nil ])
    expect(source("fbclid" => "abc")).to eq([ "meta", nil ])
    expect(source("utm_source" => "newsletter")).to eq([ "other", nil ])
    expect(source({})).to eq([ "direct", nil ])
  end
end
